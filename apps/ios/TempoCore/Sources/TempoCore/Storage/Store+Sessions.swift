import Foundation
import GRDB

extension Store {
    /// Saves the live session: its row, its ticked sets and the draft, all or nothing.
    public func saveOpen(_ workout: OpenWorkout, now: Date) async throws {
        let catalogue = catalogue
        try await write(now: now) { write in
            try Self.save(workout, write, catalogue)
        }
    }

    /// Ends the live session. Open sets are dropped; with nothing ticked it stays open.
    public func finishOpen(_ workout: OpenWorkout, at end: Date) async throws {
        let catalogue = catalogue
        try await write(now: end) { write in
            guard workout.blocks.contains(where: { $0.sets.contains(where: \.isDone) }) else {
                throw StoreError.nothingLogged
            }
            try Self.save(workout, write, catalogue)
            try Self.close(workout.id, endedAt: end.epochMilliseconds, write)
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Throws the live session away. A finished session is never touched.
    public func leaveOpen(id: String, now: Date) async throws {
        try await write(now: now) { write in
            try Self.discard(id, write.db)
        }
    }

    /// How a finished session felt, which decides the next weight bump.
    public func setFeel(session: String, feel: String?, now: Date) async throws {
        let catalogue = catalogue
        try await write(now: now) { write in
            guard var row = try SessionRecord.finished.filter(Column("id") == session).fetchOne(write.db) else {
                throw StoreError.notFound
            }
            row.feel = feel
            try write.put(row)
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Corrects a set of a finished session.
    public func fixSet(id: String, fact: SetFact, entered: EnteredWeight?, now: Date) async throws {
        guard fact.weightKg.isFinite, fact.weightKg >= 0 else {
            throw StoreError.weightOutOfRange
        }
        let catalogue = catalogue
        try await write(now: now) { write in
            var row = try Self.pastSet(id, write.db)
            let hold = try row.holdSeconds != nil || Cache.moves(write.db, catalogue)[row.exercise]?.hold == true
            row.weightKg = fact.weightKg
            row.setCount(fact.reps, hold: hold)
            row.rpe = storedRpe(fact.rpe)
            row.enteredWeight = entered?.value
            row.enteredUnit = entered?.unit
            try write.put(row)
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Removes a set; a session with none left goes too.
    public func deleteSet(id: String, now: Date) async throws {
        let catalogue = catalogue
        try await write(now: now) { write in
            let row = try Self.pastSet(id, write.db)
            try write.setDeleted(SetRecord.self, id: id, true)
            if try SetRecord.live.filter(Column("session_id") == row.sessionId).fetchCount(write.db) == 0 {
                try write.setDeleted(SessionRecord.self, id: row.sessionId, true)
            }
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Removes a finished session and its sets.
    public func deleteSession(id: String, now: Date) async throws {
        let catalogue = catalogue
        try await write(now: now) { write in
            guard try SessionRecord.finished.filter(Column("id") == id).fetchCount(write.db) == 1 else {
                throw StoreError.notFound
            }
            try write.delete(SetRecord.self, where: Column("session_id") == id)
            try write.setDeleted(SessionRecord.self, id: id, true)
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Works out everything derived again from the facts.
    public func rebuildCache() async throws {
        let catalogue = catalogue
        try await database.writer.write { db in
            try Cache.rebuild(db, catalogue)
        }
    }

    /// A live set of a finished session.
    private static func pastSet(_ id: String, _ db: Database) throws -> SetRecord {
        guard let row = try SetRecord.live.filter(Column("id") == id).fetchOne(db),
              try SessionRecord.finished.filter(Column("id") == row.sessionId).fetchCount(db) == 1 else {
            throw StoreError.notFound
        }
        return row
    }

    private static func discard(_ id: String, _ db: Database) throws {
        let open = SessionRecord.filter(Column("id") == id && Column("ended_at") == nil)
        if try open.fetchCount(db) == 1 {
            // The sets and the draft go with it.
            try open.deleteAll(db)
        }
    }

    private static func close(_ id: String, endedAt: Int64, _ write: Write) throws {
        guard var row = try SessionRecord.fetchOne(write.db, key: id) else {
            throw StoreError.notFound
        }
        row.endedAt = max(endedAt, row.startedAt)
        try write.put(row)
        try write.db.execute(sql: "DELETE FROM session_draft WHERE session_id = ?", arguments: [id])
    }

    /// Only one session can be open, so a stray one is finished if it holds anything, else removed.
    private static func settleOthers(than id: String, _ write: Write, _ catalogue: Catalogue) throws {
        let others = try SessionRecord.live.filter(Column("ended_at") == nil && Column("id") != id).fetchAll(write.db)
        for other in others {
            let last = try Int64.fetchOne(
                write.db, sql: "SELECT MAX(done_at) FROM \"set\" WHERE session_id = ? AND deleted_at IS NULL",
                arguments: [other.id]
            )
            if let last {
                try close(other.id, endedAt: last, write)
                try Cache.rebuild(write.db, catalogue)
            } else {
                try discard(other.id, write.db)
            }
        }
    }

    private static func save(_ workout: OpenWorkout, _ write: Write, _ catalogue: Catalogue) throws {
        let db = write.db
        let old = try SessionRecord.fetchOne(db, key: workout.id)
        // A late save must not reopen a session that is already over.
        if let old, old.endedAt != nil || old.deletedAt != nil {
            throw StoreError.notFound
        }
        try settleOthers(than: workout.id, write, catalogue)
        let zone = TimeZone(identifier: workout.timeZone) ?? .gmt
        let started = workout.startedAt.epochMilliseconds
        var session = old ?? SessionRecord(
            id: workout.id, startedAt: started, timeZone: workout.timeZone,
            localDay: LocalDay(workout.startedAt, in: zone).description,
            localHour: localHour(workout.startedAt, in: zone), quiet: workout.quiet, source: "live"
        )
        session.planId = workout.planId
        session.planName = workout.planName
        session.quiet = workout.quiet
        if session != old {
            try write.put(session)
        }
        try saveSets(workout, session, write, catalogue)
        try db.execute(
            sql: """
                INSERT INTO session_draft(session_id, json, updated_at) VALUES (?, ?, ?)
                ON CONFLICT(session_id) DO UPDATE SET json = excluded.json, updated_at = excluded.updated_at
                """,
            arguments: [workout.id, try JSONEncoder().encode(workout), write.now.epochMilliseconds]
        )
    }

    /// Writes only the ticked sets that changed, and removes the rows no longer ticked.
    private static func saveSets(
        _ workout: OpenWorkout, _ session: SessionRecord, _ write: Write, _ catalogue: Catalogue
    ) throws {
        let db = write.db
        let rows = try SetRecord.filter(Column("session_id") == workout.id).fetchAll(db)
        var old = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
        let custom = try CustomMoveRow.fetchAll(db)
        let customHolds = Dictionary(custom.map { ($0.slug, $0.hold) }, uniquingKeysWith: { _, new in new })
        for (position, block) in workout.blocks.enumerated() {
            let hold = catalogue[block.exercise]?.hold ?? customHolds[block.exercise] ?? false
            for set in block.sets {
                guard let seq = set.doneSeq else {
                    continue
                }
                var row = SetRecord(
                    id: set.id, sessionId: workout.id, exercise: block.exercise, block: position, seq: seq,
                    doneAt: set.doneAt ?? session.startedAt, localDay: set.doneDay?.description ?? session.localDay,
                    weightKg: set.weightKg, rpe: storedRpe(set.rpe), enteredWeight: set.entered?.value,
                    enteredUnit: set.entered?.unit
                )
                row.setCount(set.reps, hold: hold)
                if let before = old.removeValue(forKey: set.id) {
                    row.ownerId = before.ownerId
                    row.createdBy = before.createdBy
                    row.createdAt = before.createdAt
                    row.updatedAt = before.updatedAt
                    row.notes = before.notes
                    if row == before {
                        continue
                    }
                }
                try write.put(row)
            }
        }
        // Open sessions never sync, so an unticked set leaves no trace.
        for id in old.keys {
            try SetRecord.filter(Column("id") == id).deleteAll(db)
        }
    }

    static func localHour(_ instant: Date, in zone: TimeZone) -> Int {
        let seconds = Int(instant.timeIntervalSince1970.rounded(.down)) + zone.secondsFromGMT(for: instant)
        return ((seconds % 86_400) + 86_400) % 86_400 / 3600
    }
}
