import Foundation
import GRDB

extension Store {
    func applyPage(_ page: SyncPage, binding: SyncBinding, now: Date, zone: TimeZone) async throws -> SyncReport {
        let catalogue = catalogue
        return try await write(now: now) { write in
            try Self.checkAccount(binding, write.db)
            var pull = SyncPull(write: write, zone: zone)
            for move in page.moves {
                try pull.merge(.move, move.rev, move.values.record, move.values.deleted, values: SyncMove.init)
            }
            for workout in page.workouts {
                try pull.workout(workout)
            }
            if pull.report.changed {
                try Cache.rebuild(write.db, catalogue)
            }
            try write.db.execute(sql: "UPDATE sync_state SET cursor = ?", arguments: [page.next])
            return pull.report
        }
    }
}

extension Write {
    // A chat can remove or restore the last set without changing the session's version.
    func reconcileEmpty(_ session: SyncSession) throws -> Bool {
        let id = session.id
        guard let saved = try SessionRecord.fetchOne(db, key: id),
              try Int.fetchOne(db, sql: """
                SELECT n FROM sync_dirty WHERE table_name = 'session' AND id = ?
                """, arguments: [id]) == nil else {
            return false
        }
        let eligible = !session.deleted && session.legacySets == nil && session.legacyVolumeKg == nil
        let empty = try eligible && SetRecord.live.filter(Column("session_id") == id).fetchCount(db) == 0
        // A late edit may need resending while the session is hidden only on this phone.
        try db.cachedStatement(sql: """
            UPDATE sync_row SET locally_hidden = ? WHERE table_name = 'session' AND id = ? AND locally_hidden != ?
            """).execute(arguments: [empty, id, empty])
        guard !session.deleted else {
            return false
        }
        guard empty != (saved.deletedAt != nil) else {
            return false
        }
        try setDeleted(SessionRecord.self, id: id, empty)
        try SyncKey(.session, id).clear(db)
        return true
    }
}

private struct SyncPull {
    let write: Write
    let zone: TimeZone
    var report = SyncReport()
    private(set) var retryOversized = false

    mutating func workout(_ workout: SyncWorkout) throws {
        retryOversized = false
        let id = workout.id
        let db = write.db
        let previous = try SessionRecord.fetchOne(db, key: id)
        if let previous, previous.endedAt == nil {
            return
        }
        guard let session = workout.session, session.values.id == id else {
            throw StoreError.corrupt("sync session")
        }
        let incoming = session.values
        let row = incoming.record(previous: previous, zone: zone)
        try merge(.session, session.rev, row, incoming.deleted, values: SyncSession.init)
        let sessionZone = TimeZone(identifier: row.timeZone) ?? zone
        for set in workout.sets {
            let record = set.values.record(session: id, zone: sessionZone)
            try merge(.set, set.rev, record, set.values.deleted, values: SyncSet.init)
        }

        // Let every echo on this page settle before counting the remaining changes.
        if retryOversized {
            try SyncKey.retryOversized(id, db)
        }
        if try write.reconcileEmpty(incoming) {
            report.changed = true
        }
    }

    mutating func merge<Record: SyncedRow, Values: Codable & Equatable>(
        _ kind: SyncResult.Kind, _ rev: Int64?, _ record: Record, _ deleted: Bool,
        values: (Record) throws -> Values
    ) throws {
        guard let rev, rev > 0 else {
            throw StoreError.corrupt("sync revision")
        }
        let db = write.db
        let key = SyncKey(kind, record.id)
        let state = try Row.fetchOne(db, sql: """
            SELECT r.rev, r.sent, r.problem, r.locally_hidden, d.n FROM (SELECT ? AS table_name, ? AS id)
            LEFT JOIN sync_row r USING (table_name, id) LEFT JOIN sync_dirty d USING (table_name, id)
            """, arguments: [key.table, key.id])
        let known: Int64? = state?["rev"]
        let dirty: Int64? = state?["n"]
        let problem: String? = state?["problem"]
        // The same version can still bring news: the end of a workout moves with its last set, and an acknowledgement
        // carries the version of a chat's edit we have not seen.
        let again = rev == known && dirty == nil && problem == nil
        guard rev > (known ?? 0) || again else {
            return
        }
        var old = try Record.fetchOne(db, key: key.id)
        let hidden: Bool? = state?["locally_hidden"]
        if hidden == true {
            old?.deletedAt = nil
        }
        if let set = record as? SetRecord, let other = old as? SetRecord, set.sessionId != other.sessionId {
            throw StoreError.corrupt("sync set session")
        }
        var record = record
        record.deletedAt = deleted ? write.now.epochMilliseconds : nil
        let incoming = try values(record)
        let differs = try old.map(values) != incoming
        if again {
            if differs {
                try replace(record, deleted, key)
            }
            return
        }
        let sent: String? = state?["sent"]
        try key.accept(rev, db)
        if problem == "workout_too_large" {
            retryOversized = true
        }
        if let sent, try SyncAttempts.values(Values.self, sent).contains(incoming) {
            // An older request may commit even after our undo got a no-op acknowledgement.
            if dirty == nil && differs {
                try db.execute(sql: "INSERT INTO sync_dirty VALUES (?, ?, 1)", arguments: [key.table, key.id])
            }
            return
        }
        if dirty != nil {
            report.replaced += 1
        }
        if differs {
            try replace(record, deleted, key)
        }
        try key.clear(db)
    }

    private mutating func replace<Record: SyncedRow>(_ record: Record, _ deleted: Bool, _ key: SyncKey) throws {
        try write.put(record, deleted: deleted)
        try key.clear(write.db)
        report.changed = true
        report.received += 1
    }
}
