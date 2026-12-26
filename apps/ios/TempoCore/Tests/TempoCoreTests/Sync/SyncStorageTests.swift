import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Sync storage and wire format", .serialized)
struct SyncStorageTests {
    @Test("v3 data is adopted without rewriting its owner or exporting sync metadata")
    func migrate() async throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: "v3-session-plan-name")
        let now = try Fixed.now
        let id = UUID().uuidString.lowercased()
        try await queue.write { db in
            let write = Write(db: db, owner: "person-1", now: now, ids: IdSource())
            try write.put(PersonRow(Fixed.person()))
            try write.put(SessionRecord(
                id: id, startedAt: 10, endedAt: 20, timeZone: "UTC", localDay: "1970-01-01", localHour: 0,
                planName: "Walk", quiet: false, source: "import", legacySets: 1
            ))
        }
        let store = Store(database: try AppDatabase(queue), catalogue: Lifts.catalogue)
        let before = try await store.exportJSON(now: now)
        #expect(try await store.syncStatus().pending == 0)
        try await store.bindAccount(id: "sam")
        #expect(try await store.syncStatus().pending == 1)
        let engine = SyncEngine(store: store, transport: SyncServer())
        #expect(try await engine.sync(now: now, zone: .gmt).sent == 1)
        #expect(try await store.exportJSON(now: now) == before)
        let row = try await store.read { try SessionRecord.fetchOne($0, key: id) }
        #expect(row?.ownerId == "person-1" && row?.planName == "Walk")
    }

    @Test("Changing accounts requires unbinding and wiping a profile clears every table")
    func accounts() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let store = phone.store
        try await Lifts.finish(store, phone.workout())
        try await phone.sync()
        await #expect(throws: StoreError.otherAccount) {
            try await store.bindAccount(id: "bob")
        }
        #expect(try await store.boundAccount() == "sam")
        #expect(try await store.syncStatus().pending == 0)
        try await store.unbindAccount()
        #expect(try await store.boundAccount() == nil)
        #expect(try await store.syncStatus().lastSyncedAt == nil)
        #expect(try await store.syncStatus().pending == 2)
        #expect(try await Fixed.count(store, "sync_row") == 0)
        await #expect(throws: StoreError.notFound) { try await phone.sync() }
        try await store.bindAccount(id: "bob")
        await #expect(throws: StoreError.otherAccount) { try await phone.sync() }
        let next = SyncEngine(store: store, transport: SyncServer())
        #expect(try await next.sync(now: Fixed.now, zone: .gmt).sent == 2)
        try await store.deleteEverything()
        for name in Schema.localTables + Schema.syncedTables + Schema.syncTables {
            #expect(try await Fixed.count(store, name) == 0, "\(name)")
        }
        #expect(try await store.boundAccount() == nil)
    }

    @Test("A pull cannot advance a replacement log even when the same user signs back in")
    func sameAccount() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let session = SyncSession(id: try phone.workout().id, startedAt: 1, endedAt: 2, source: "import", legacySets: 2)
        await server.chat(session, [])
        await server.duringPull { _ in
            try await phone.store.deleteEverything()
            try await phone.store.createPerson(Fixed.person(), now: Fixed.now)
            try await phone.store.bindAccount(id: "sam")
        }
        await #expect(throws: StoreError.otherAccount) { try await phone.sync() }
        #expect(try await phone.store.syncStart().cursor == 0)
        #expect(try await Fixed.count(phone.store, "session") == 0)
    }

    @Test("An answer for a previous binding cannot acknowledge another account's log")
    func staleReply() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        try await Lifts.finish(phone.store, phone.workout())
        await server.duringPush {
            try await phone.store.unbindAccount()
            try await phone.store.bindAccount(id: "other")
        }
        await #expect(throws: StoreError.otherAccount) { try await phone.sync() }
        #expect(try await phone.store.syncStatus().pending == 2)
        #expect(try await Fixed.count(phone.store, "sync_row") == 0)
    }

    @Test("Repeated writes and outer conflict clauses increment only the row they changed")
    func triggers() async throws {
        let store = try await Fixed.store()
        try await Fixed.insertSession(store)
        let counts = try await store.write(now: Fixed.now) { write in
            try write.db.execute(sql: """
                UPDATE OR ABORT session SET quiet = 1;
                INSERT INTO session SELECT * FROM session WHERE true
                    ON CONFLICT(id) DO UPDATE SET quiet = 0;
                UPDATE OR IGNORE "set" SET weight_kg = 25;
                INSERT OR IGNORE INTO "set" SELECT * FROM "set";
                """)
            return try Int.fetchAll(write.db, sql: "SELECT n FROM sync_dirty ORDER BY table_name")
        }
        #expect(counts == [3, 2])
    }

    @Test("A broken page rolls back both its earlier rows and the cursor")
    func rollback() async throws {
        let phone = try await Phone(SyncServer())
        let move = SyncMove(id: UUID().uuidString.lowercased(), name: "Sled", muscle: "Legs", equipment: "Machine", baseKg: 10, reps: 5)
        let page = SyncPage(moves: [SyncRow(move, rev: 1)], workouts: [SyncWorkout(id: "bad", session: nil, sets: [])], next: 2)
        await #expect(throws: StoreError.corrupt("sync session")) {
            let binding = try await phone.store.syncStart().binding
            return try await phone.store.applyPage(page, binding: binding, now: Fixed.now, zone: .gmt)
        }
        #expect(try await phone.store.syncStart().cursor == 0)
        #expect(try await Fixed.count(phone.store, "custom_move") == 0)
        #expect(try await Fixed.count(phone.store, "sync_row") == 0)
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("JSON uses snake case, explicit nulls and exact milliseconds, and ignores extra fields")
    func wire() throws {
        let data = Data("""
            {"next":12,"more":false,"unknown":1,"moves":[],"workouts":[{"id":"s","sets":[],"session":{
                "id":"s","rev":12,"deleted":false,"started_at":9007199254740993,"ended_at":9007199254740994,
                "local_hour":null,"source":"backfill","extra":"ignore","quiet":true
            }}]}
            """.utf8)
        let page = try JSONDecoder().decode(SyncPage.self, from: data)
        let session = try #require(page.workouts.first?.session)
        #expect(session.rev == 12 && session.values.startedAt == 9_007_199_254_740_993)
        let set = SyncSet(id: "a", exercise: Lifts.bench, block: 0, seq: 1, doneAt: 12, weightKg: 61.235, setNumber: 1)
        let workout = SyncWorkout(id: "s", session: nil, sets: [SyncRow(set)])
        let json = try ColumnJSON.text(workout)
        #expect(json.contains(#""session":null"#) && json.contains(#""base_rev":null"#))
        #expect(json.contains(#""weight_kg":61.235"#) && json.contains(#""set_number":1"#))
        #expect(!json.contains(#""rev":"#) && !json.contains("values"))
        #expect(try ColumnJSON.value(SyncWorkout.self, json) == workout)
    }
}
