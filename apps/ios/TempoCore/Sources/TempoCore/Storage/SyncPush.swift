import Foundation
import GRDB

extension Store {
    func collectPush(binding: SyncBinding, now: Date) async throws -> SyncBatch {
        try await database.writer.write { db in
            try Self.checkAccount(binding, db)
            var batch = SyncBatch(now: now)
            try batch.collect(db)
            if batch.versions.isEmpty {
                try db.execute(sql: "UPDATE sync_state SET last_synced_at = ?", arguments: [now.epochMilliseconds])
            }
            try Task.checkCancellation()
            return batch
        }
    }

    func applyResults(_ reply: SyncPushResult, batch: SyncBatch, binding: SyncBinding, now: Date) async throws -> SyncReport {
        let catalogue = catalogue
        return try await write(now: now) { write in
            let db = write.db
            try Self.checkAccount(binding, db)
            var report = SyncReport()
            var accepted: Set<String> = []
            var pending = batch.versions
            for result in reply.results {
                let key = SyncKey(result.kind, result.id)
                guard let n = pending.removeValue(forKey: key) else {
                    throw StoreError.corrupt("unexpected sync result")
                }
                switch result.status {
                case .ok:
                    guard let rev = result.rev, rev > 0 else {
                        throw StoreError.corrupt("sync revision")
                    }
                    try key.accept(rev, db, late: batch.late[key])
                    try key.clear(db, ifUnchanged: n)
                    switch result.kind {
                    case .session: accepted.insert(result.id)
                    case .move: try key.retrySets(db)
                    case .set: break
                    }
                    report.sent += 1
                case .conflict:
                    // The refused retry cannot be the echo. An earlier timed-out push still can.
                    try db.execute(
                        sql: "UPDATE sync_row SET sent = ? WHERE table_name = ? AND id = ?",
                        arguments: [batch.previous[key], key.table, key.id]
                    )
                    continue
                case .rejected:
                    try key.refuse(result.reason ?? "rejected", db, n: n)
                    report.refused += 1
                }
            }
            guard pending.isEmpty else {
                throw StoreError.corrupt("missing sync result")
            }
            // An idempotent retry may be the last acknowledgement after chat removed the final set.
            for workout in batch.body.workouts where accepted.contains(workout.id) {
                if let session = workout.session, try write.reconcileEmpty(session.values) {
                    report.changed = true
                }
            }
            if report.changed {
                try Cache.rebuild(db, catalogue)
            }
            return report
        }
    }
}

/// The dirty counters are local to this request and never leave the phone.
struct SyncBatch: Sendable {
    let now: Date
    var body = SyncPush()
    var versions: [SyncKey: Int64] = [:]
    var previous: [SyncKey: String] = [:]
    var late: [SyncKey: String] = [:]
    var refused = 0

    fileprivate mutating func collect(_ db: Database) throws {
        let moves = try Row.fetchAll(db, sql: """
            SELECT m.*, d.n, r.rev, r.sent, r.late FROM sync_dirty d JOIN custom_move m ON m.id = d.id
            LEFT JOIN sync_row r ON r.table_name = d.table_name AND r.id = d.id
            WHERE d.table_name = 'custom_move' ORDER BY m.id
            """)
        for row in moves {
            // Finish the moves before any workout that might refer to them.
            if body.moves.count == 200 {
                return
            }
            if let pending = try candidate(.move, row, db) {
                let move = try SyncMove(CustomMoveRow(row: row))
                guard SyncLimits.fit(move) else {
                    try pending.key.refuse("invalid_values", db, n: pending.n)
                    refused += 1
                    continue
                }
                body.moves.append(try save(move, pending, db))
            }
        }

        let ids = try String.fetchAll(db, sql: """
            SELECT id FROM session WHERE ended_at IS NOT NULL AND id IN (
                SELECT id FROM sync_dirty WHERE table_name = 'session'
                UNION
                SELECT s.session_id FROM sync_dirty d JOIN "set" s ON s.id = d.id WHERE d.table_name = 'set'
            ) ORDER BY id
            """)
        var remaining = 1000
        let oversized = try Bool.fetchOne(db, sql: """
            SELECT EXISTS(SELECT 1 FROM sync_row WHERE problem = 'workout_too_large')
            """) ?? false
        for id in ids {
            if body.workouts.count == 50 || remaining == 0 {
                break
            }
            if oversized {
                try SyncKey.retryOversized(id, db)
            }
            let row = try Row.fetchOne(db, sql: """
                SELECT w.*, d.n, r.rev, r.sent, r.late, r.locally_hidden FROM session w
                JOIN sync_dirty d ON d.table_name = 'session' AND w.id = d.id
                LEFT JOIN sync_row r ON r.table_name = d.table_name AND r.id = d.id
                WHERE w.id = ?
                """, arguments: [id])
            let parent = try row.flatMap { try candidate(.session, $0, db) }
            // Number against the whole workout even when just one set is being corrected.
            let sets = try Row.fetchAll(db, sql: """
                SELECT s.*, d.n, r.rev, r.sent, r.late FROM (
                    SELECT t.*, COUNT(*) FILTER (WHERE t.deleted_at IS NULL OR known.rev IS NOT NULL OR known.sent IS NOT NULL)
                        OVER (PARTITION BY exercise ORDER BY seq, t.id) AS set_number
                    FROM "set" t LEFT JOIN sync_row known ON known.table_name = 'set' AND known.id = t.id
                    WHERE t.session_id = ?
                ) s JOIN sync_dirty d ON d.table_name = 'set' AND s.id = d.id
                LEFT JOIN sync_row r ON r.table_name = d.table_name AND r.id = d.id
                ORDER BY s.seq, s.id
                """, arguments: [id])
            var children: [Candidate] = []
            for row in sets {
                if let child = try candidate(.set, row, db) {
                    children.append(child)
                }
            }
            let session = try parent.map { try SyncSession(SessionRecord(row: $0.row)) }
            let values = try children.map { try SyncSet(SetRecord(row: $0.row)) }
            // One value the server cannot take holds back the workout, which goes whole once it is corrected.
            let fits = children.count <= 1000 && session.map(SyncLimits.fit) ?? true && values.allSatisfy(SyncLimits.fit)
            if !fits || !Self.valid(id) {
                let reason = fits ? "invalid_id" : "workout_too_large"
                for item in [parent].compactMap({ $0 }) + children {
                    try item.key.refuse(reason, db, n: item.n)
                    refused += 1
                }
                continue
            }
            if children.count > remaining {
                break
            }
            if parent == nil && children.isEmpty {
                continue
            }
            var workout = SyncWorkout(id: id, session: nil, sets: [])
            if let parent, var offer = session {
                let hidden: Bool? = parent.row["locally_hidden"]
                if hidden == true {
                    offer.deleted = false
                }
                workout.session = try save(offer, parent, db)
            }
            for (child, offer) in zip(children, values) {
                var set = try save(offer, child, db)
                // The server never echoes the set number.
                set.values.setNumber = child.row["set_number"]
                workout.sets.append(set)
            }
            remaining -= children.count
            body.workouts.append(workout)
        }
    }

    private struct Candidate {
        let key: SyncKey
        let row: Row
        let n: Int64
    }

    private static func valid(_ id: String) -> Bool {
        UUID(uuidString: id)?.uuidString.lowercased() == id
    }

    private mutating func candidate(_ kind: SyncResult.Kind, _ row: Row, _ db: Database) throws -> Candidate? {
        let key = SyncKey(kind, row["id"])
        let n: Int64 = row["n"]
        // An attempted insert with a lost reply may already exist on the server. A deleted move always goes: a plan can
        // still name it, and the server only takes sets of a move it knows.
        if kind != .move && row["deleted_at"] != nil && row["rev"] == nil && row["sent"] == nil {
            try key.clear(db)
            try db.execute(sql: "DELETE FROM sync_row WHERE table_name = ? AND id = ?", arguments: [key.table, key.id])
            return nil
        }
        guard Self.valid(key.id) else {
            try key.refuse("invalid_id", db, n: n)
            refused += 1
            return nil
        }
        return Candidate(key: key, row: row, n: n)
    }

    private mutating func save<Values>(_ values: Values, _ item: Candidate, _ db: Database) throws -> SyncRow<Values> {
        versions[item.key] = item.n
        previous[item.key] = item.row["sent"]
        let sent = try SyncAttempts.adding(values, to: previous[item.key])
        if let unanswered = previous[item.key] {
            // Each keeps its own time, so a new one never makes an old one last longer.
            let new = try SyncAttempts.values(Values.self, unanswered)
            let old = try SyncAttempts.values(LatePush<Values>.self, item.row["late"]).filter { !new.contains($0.value) }
            late[item.key] = try ColumnJSON.text(old + new.map { LatePush(at: now.epochMilliseconds, value: $0) })
        }
        try db.cachedStatement(sql: """
            INSERT INTO sync_row(table_name, id, sent) VALUES (?, ?, ?)
            ON CONFLICT(table_name, id) DO UPDATE SET sent = excluded.sent, problem = NULL
            """).execute(arguments: [item.key.table, item.key.id, sent])
        return SyncRow(values, baseRev: item.row["rev"])
    }
}
