import Foundation
import GRDB

extension Store {
    /// The first run: makes the phone's one person.
    public func createPerson(_ person: Person, now: Date) async throws {
        try await write(now: now, owner: person.id) { write in
            guard try PersonRow.live.fetchCount(write.db) == 0 else {
                throw StoreError.personExists
            }
            try write.put(PersonRow(person))
        }
    }

    /// Saves the person's settings.
    public func updatePerson(_ person: Person, now: Date) async throws {
        try await write(now: now) { write in
            guard try PersonRow.live.fetchOne(write.db)?.id == person.id else {
                throw StoreError.notFound
            }
            try write.put(PersonRow(person))
        }
    }

    /// Records a new weekly goal from today; a second change on one day replaces the first.
    public func setWeekGoal(_ goal: Int, now: Date, zone: TimeZone) async throws {
        let day = LocalDay(now, in: zone).description
        let catalogue = catalogue
        try await write(now: now) { write in
            let old = try GoalChangeRow.live.filter(Column("local_day") == day).fetchOne(write.db)
            // Flying west can make today earlier than the last change, which would then win over this one.
            try write.delete(GoalChangeRow.self, where: Column("local_day") > day)
            try write.put(GoalChangeRow(id: old?.id ?? write.newId(), localDay: day, weekGoal: goal))
            // The week goal milestone depends on the goals.
            try Cache.rebuild(write.db, catalogue)
        }
    }

    /// Saves a move the person made and returns it with its permanent slug.
    @discardableResult
    public func saveCustomMove(_ move: Move, now: Date) async throws -> Move {
        let catalogue = catalogue
        return try await write(now: now) { write in
            let old = try CustomMoveRow.filter(Column("slug") == move.slug).fetchOne(write.db)
            let id = old?.id ?? write.newId()
            let row = CustomMoveRow(id: id, slug: old?.slug ?? "custom-\(id)", move: move)
            try write.put(row)
            // Past sets of the move are judged by what it is now.
            if let old, old.value.traits != row.value.traits {
                try Cache.rebuild(write.db, catalogue)
            }
            return row.value
        }
    }

    /// Takes a move the person made out of the library. Logged sets and plans keep it.
    public func deleteCustomMove(slug: String, now: Date) async throws {
        try await write(now: now) { try $0.delete(CustomMoveRow.self, where: Column("slug") == slug) }
    }

    /// Sets a move's weight step, rest time and machine; all nil removes the preference.
    public func setMovePref(_ pref: MovePref, exercise: String, now: Date) async throws {
        try await updateMovePref(exercise: exercise, now: now) { $0 = pref }
    }

    /// Changes part of a move's preference, starting from what is stored now.
    public func updateMovePref(exercise: String, now: Date, _ edit: @escaping @Sendable (inout MovePref) -> Void) async throws {
        let catalogue = catalogue
        try await write(now: now) { write in
            let old = try MovePrefRow.live.filter(Column("exercise") == exercise).fetchOne(write.db)
            var pref = old?.value ?? MovePref()
            edit(&pref)
            if pref.weightStepKg == nil && pref.restSeconds == nil && pref.machine == nil {
                try write.delete(MovePrefRow.self, where: Column("exercise") == exercise)
            } else {
                try write.put(MovePrefRow(
                    id: old?.id ?? write.newId(), exercise: exercise, weightStepKg: pref.weightStepKg,
                    restSeconds: pref.restSeconds, machine: pref.machine
                ))
            }
            // The next bump is one weight step.
            if old?.value.stepKg != pref.stepKg {
                try Cache.rebuild(write.db, catalogue)
            }
        }
    }

    /// Changes today's easy day or added moves, starting from what is stored now.
    public func updateDayFlag(now: Date, zone: TimeZone, _ edit: @escaping @Sendable (inout DayFlag) -> Void) async throws {
        let day = LocalDay(now, in: zone).description
        try await write(now: now) { write in
            let old = try DayFlagRow.live.filter(Column("local_day") == day).fetchOne(write.db)
            var flag = old?.value ?? DayFlag()
            edit(&flag)
            try write.put(DayFlagRow(
                id: old?.id ?? write.newId(), localDay: day, easy: flag.easy, extraMoves: flag.extraMoves
            ))
        }
    }

    /// Records what hurts and until when, ending any earlier one.
    public func setHurt(_ hurt: Hurt, now: Date) async throws {
        try await write(now: now) { write in
            try Self.clear(HurtRow.self, write)
            try write.put(HurtRow(id: write.newId(), area: hurt.area, untilDay: hurt.untilDay.description))
        }
    }

    /// Nothing hurts any more.
    public func clearHurt(now: Date) async throws {
        try await write(now: now) { try Self.clear(HurtRow.self, $0) }
    }

    /// Starts a break through `until`, replacing any earlier one.
    public func startBreak(until: LocalDay, now: Date) async throws {
        try await write(now: now) { write in
            try Self.clear(BreakRow.self, write)
            try write.put(BreakRow(id: write.newId(), untilDay: until.description))
        }
    }

    /// Ends the break.
    public func endBreak(now: Date) async throws {
        try await write(now: now) { try Self.clear(BreakRow.self, $0) }
    }

    private static func clear<Row: SyncedRow>(_: Row.Type, _ write: Write) throws {
        let ms = write.now.epochMilliseconds
        try Row.live.filter(Column("cleared_at") == nil).updateAll(write.db, [
            Column("cleared_at").set(to: ms), Column("updated_at").set(to: ms),
        ])
    }
}

// Readers for the snapshot, so it can gather everything in one transaction.
extension Store {
    static func person(_ db: Database) throws -> Person? {
        try PersonRow.live.fetchOne(db)?.value
    }

    /// The newest goal change, or 3 before there is one.
    static func weekGoal(_ db: Database) throws -> Int {
        try GoalChangeRow.live.order(Column("local_day").desc).fetchOne(db)?.weekGoal ?? 3
    }

    static func customMoves(_ db: Database) throws -> [Move] {
        try CustomMoveRow.live.order(Column("id")).fetchAll(db).map(\.value)
    }

    /// Moves the person made and deleted, which sets and plans can still name.
    static func retiredMoves(_ db: Database) throws -> [Move] {
        try CustomMoveRow.filter(Column("deleted_at") != nil).order(Column("id")).fetchAll(db).map(\.value)
    }

    static func prefs(_ db: Database) throws -> [String: MovePref] {
        let rows = try MovePrefRow.live.fetchAll(db)
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.exercise, $0.value) })
    }

    static func dayFlag(_ db: Database, today: LocalDay) throws -> DayFlag {
        try DayFlagRow.live.filter(Column("local_day") == today.description).fetchOne(db)?.value ?? DayFlag()
    }

    static func hurt(_ db: Database, today: LocalDay) throws -> Hurt? {
        let open = HurtRow.live.filter(Column("cleared_at") == nil && Column("until_day") >= today.description)
        guard let row = try open.order(Column("created_at").desc, Column("id").desc).fetchOne(db) else {
            return nil
        }
        return Hurt(area: row.area, untilDay: try storedDay(row.untilDay))
    }

    static func breakUntil(_ db: Database) throws -> LocalDay? {
        let open = BreakRow.live.filter(Column("cleared_at") == nil)
        let row = try open.order(Column("created_at").desc, Column("id").desc).fetchOne(db)
        return try row.map { try storedDay($0.untilDay) }
    }
}
