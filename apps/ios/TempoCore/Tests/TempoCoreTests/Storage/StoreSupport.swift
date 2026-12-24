import Foundation
import GRDB
import Testing
@testable import TempoCore

enum Fixed {
    static func zone(_ name: String) throws -> TimeZone {
        try #require(TimeZone(identifier: name))
    }

    static var melbourne: TimeZone {
        get throws { try zone("Australia/Melbourne") }
    }

    /// A wall-clock instant in a zone.
    static func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, in zone: TimeZone) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try #require(calendar.date(from: parts))
    }

    static var now: Date {
        get throws { try at(2026, 3, 10, 12, in: melbourne) }
    }

    static func person(id: String = "person-1") -> Person {
        Person(id: id, displayName: "Sam", trainGoal: "strength", kit: ["Full gym"], theme: "ink")
    }

    /// A store with its person already made.
    static func store(_ database: AppDatabase? = nil) async throws -> Store {
        let store = Store(database: try database ?? .inMemory(), catalogue: Catalogue(moves: []))
        try await store.createPerson(person(), now: now)
        return store
    }

    static func meal(_ kcal: Int, items: [MealItem] = []) -> Breakdown {
        Breakdown(items: items, questions: [], answers: [], estimateKcal: kcal, totalKcal: kcal)
    }

    static func count(_ store: Store, _ table: String, live: Bool = false) async throws -> Int {
        let filter = live ? " WHERE deleted_at IS NULL" : ""
        return try await store.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"\(table)\"\(filter)") ?? 0
        }
    }

    /// A finished session with one set, written directly because saving sessions is not this part.
    static func insertSession(_ store: Store) async throws {
        try await store.write(now: now) { write in
            let owner = write.owner
            try write.db.execute(sql: """
                INSERT INTO session(id, owner_id, created_by, created_at, updated_at, started_at, ended_at, time_zone,
                    local_day, local_hour, quiet, source)
                VALUES ('s1', ?, ?, 1, 1, 1, 2, 'Australia/Melbourne', '2026-03-10', 12, 0, 'live')
                """, arguments: [owner, owner])
            try write.db.execute(sql: """
                INSERT INTO "set"(id, owner_id, created_by, created_at, updated_at, session_id, exercise, block, seq,
                    done_at, local_day, weight_kg, reps, rpe)
                VALUES ('t1', ?, ?, 1, 1, 's1', 'pushups', 0, 1, 2, '2026-03-10', 0, 8, 7.5)
                """, arguments: [owner, owner])
            try write.db.execute(sql: "INSERT INTO session_draft VALUES ('s1', x'7b7d', 1)")
            try write.db.execute(sql: "INSERT INTO set_pr VALUES ('t1', '[]')")
        }
    }
}
