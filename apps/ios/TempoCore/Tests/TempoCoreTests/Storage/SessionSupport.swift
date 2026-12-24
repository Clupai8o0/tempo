import Foundation
import GRDB
import Testing
@testable import TempoCore

/// Live sessions built by hand, so these tests do not depend on the workout engine.
enum Lifts {
    static let bench = "barbell-bench-press-medium-grip"
    static let squat = "barbell-full-squat"
    static let pushups = "pushups"
    static let plank = "plank"

    static let catalogue = try! Catalogue.bundled()

    static func store(_ database: AppDatabase? = nil) async throws -> Store {
        let store = Store(database: try database ?? .inMemory(), catalogue: catalogue)
        try await store.createPerson(Fixed.person(), now: Fixed.now)
        return store
    }

    struct Set {
        var kg: Double
        var reps: Int
        var rpe: Double?
        var done: Bool

        init(_ kg: Double, _ reps: Int, rpe: Double? = nil, done: Bool = true) {
            self.kg = kg
            self.reps = reps
            self.rpe = rpe
            self.done = done
        }
    }

    /// Set ids are `<session>-<block>-<set>`; ticks are numbered in block order.
    static func workout(
        _ id: String, at start: Date, quiet: Bool = false, planId: String? = nil, _ blocks: [(String, [Set])]
    ) throws -> OpenWorkout {
        let zone = try Fixed.melbourne
        var seq = 0
        let made = blocks.enumerated().map { b, block in
            WorkoutBlock(id: "\(id)-\(b)", exercise: block.0, sets: block.1.enumerated().map { s, set in
                var draft = DraftSet(id: "\(id)-\(b)-\(s)", weightKg: set.kg, reps: set.reps, rpe: set.rpe)
                if set.done {
                    seq += 1
                    draft.doneSeq = seq
                    draft.doneDay = LocalDay(start, in: zone)
                    draft.doneAt = start.epochMilliseconds + Int64(seq) * 1000
                }
                return draft
            })
        }
        return OpenWorkout(
            id: id, startedAt: start, timeZone: zone.identifier, planId: planId, quiet: quiet, blocks: made,
            nextSeq: seq + 1
        )
    }

    static func day(_ day: Int, month: Int = 3, hour: Int = 18) throws -> Date {
        try Fixed.at(2026, month, day, hour, in: Fixed.melbourne)
    }

    /// Saves and finishes a session that lasts half an hour.
    static func finish(_ store: Store, _ workout: OpenWorkout) async throws {
        try await store.finishOpen(workout, at: workout.startedAt.addingTimeInterval(1800))
    }

    static func snapshot(_ store: Store, at now: Date? = nil) async throws -> Snapshot {
        try await store.snapshot(now: now ?? day(28), zone: Fixed.melbourne)
    }

    /// Every cache table as sorted text.
    static func cache(_ store: Store) async throws -> [String] {
        try await store.read { db in
            try ["session_total", "set_pr", "lift_record", "milestone", "next_bump"].flatMap { table in
                try Row.fetchAll(db, sql: "SELECT * FROM \(table)").map { row in
                    table + " " + row.databaseValues.map(\.description).joined(separator: "|")
                }.sorted()
            }
        }
    }

    static func matchesRebuild(_ store: Store, _ note: String = "") async throws {
        let now = try await cache(store)
        try await store.rebuildCache()
        let rebuilt = try await cache(store)
        #expect(now == rebuilt, "\(note)")
    }
}
