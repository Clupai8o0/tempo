import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Storage schema and ids")
struct SchemaTests {
    @Test("Migrations apply twice without harm")
    func migrateTwice() throws {
        let queue = try DatabaseQueue()
        _ = try AppDatabase(queue)
        let again = try AppDatabase(queue)
        let applied = try again.writer.read { try AppDatabase.migrator.appliedIdentifiers($0) }
        #expect(applied == ["v1-training", "v1-food", "v1-cache", "v2-machine", "v3-session-plan-name", "v4-sync", "v5-late-pushes"])
        let tables = try again.writer.read { db in
            try String.fetchSet(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table'")
        }
        let listed = Schema.syncedTables + Schema.localTables + Schema.syncTables
        #expect(tables.subtracting(["grdb_migrations"]) == Set(listed))
        #expect(listed.count == Set(listed).count)
    }

    @Test("Unique keys hold over live rows only")
    func uniqueKeys() async throws {
        let store = try await Fixed.store()
        await #expect(throws: StoreError.personExists) {
            try await store.createPerson(Fixed.person(id: "person-2"), now: Fixed.now)
        }
        await #expect(throws: DatabaseError.self) {
            try await store.write(now: Fixed.now) { write in
                try write.put(MovePrefRow(id: "a", exercise: "pushups", restSeconds: 30))
                try write.put(MovePrefRow(id: "b", exercise: "pushups", restSeconds: 60))
            }
        }
        try await store.write(now: Fixed.now) { write in
            try write.put(MovePrefRow(id: "a", exercise: "pushups", restSeconds: 30))
            try write.setDeleted(MovePrefRow.self, id: "a", true)
            try write.put(MovePrefRow(id: "b", exercise: "pushups", restSeconds: 60))
        }
    }

    @Test("Ranges from the contract are checked, and foreign keys are on")
    func checks() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        await #expect(throws: DatabaseError.self) { try await store.setWeekGoal(8, now: now, zone: zone) }
        try await store.savePlan(Plan(id: "p", name: "A", items: []), now: now)
        await #expect(throws: DatabaseError.self) { try await store.setWeekSlot(weekday: 8, planId: "p", now: now) }
        await #expect(throws: DatabaseError.self) {
            try await store.write(now: now) { write in
                try write.put(WeekSlotRow(id: "w", weekday: 1, planId: "nothing"))
            }
        }
    }

    @Test("A write before there is a person is refused")
    func noPerson() async throws {
        let store = Store(database: try .inMemory(), catalogue: Catalogue(moves: []))
        await #expect(throws: StoreError.noPerson) { try await store.endBreak(now: Fixed.now) }
    }

    @Test("Ids are lowercase UUIDv7 and sort in the order made")
    func v7() throws {
        let source = IdSource()
        let now = try Fixed.now
        let ids = (0..<5000).map { _ in source.next(at: now) }
        #expect(ids == ids.sorted())
        #expect(Set(ids).count == ids.count)
        let first = try #require(ids.first)
        #expect(UUID(uuidString: first) != nil)
        #expect(first == first.lowercased())
        #expect(Array(first)[14] == "7")
        let later = source.next(at: now.addingTimeInterval(10))
        #expect(later > (ids.last ?? ""))
        // The phone's clock was put back a minute.
        #expect(source.next(at: now.addingTimeInterval(-50)) > later)
    }

    @Test("UUIDv5 matches the standard example")
    func v5() throws {
        let dns = try #require(UUID(uuidString: "6ba7b810-9dad-11d1-80b4-00c04fd430c8"))
        #expect(Ids.v5(namespace: dns, name: "www.example.com") == "2ed6657d-e927-568b-95e1-2665a8aea6a2")
    }
}
