import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Stored machine settings")
struct MachineStoreTests {
    @Test func aV1DatabaseKeepsItsRowsWhenMachineIsAdded() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: "v1-cache")
        try queue.write { db in
            try PersonRow(Fixed.person()).insert(db)
            try db.execute(sql: """
                INSERT INTO move_pref(id, owner_id, created_by, created_at, updated_at, exercise, weight_step_kg, rest_seconds)
                VALUES ('pref', 'person-1', 'person-1', 1, 1, 'squat', 2.5, 90)
                """)
        }
        let database = try AppDatabase(queue)
        try database.writer.read { db in
            #expect(try PersonRow.fetchCount(db) == 1)
            let row = try MovePrefRow.fetchOne(db, key: "pref")
            let pref = try #require(row)
            #expect(pref.value == MovePref(weightStepKg: 2.5, restSeconds: 90))
            #expect(pref.machine == nil)
            #expect(try AppDatabase.migrator.appliedIdentifiers(db).contains("v2-machine"))
        }
    }

    @Test func machineOnlyPreferencesPersistExportAndSurviveHistoryImport() async throws {
        struct Export: Decodable {
            struct Entry: Decodable {
                var machine: Machine?
            }
            var tables: [String: [Entry]]
        }
        let store = try await Lifts.store()
        let machine = try #require(Machine(unit: .lb, weights: [10, 20, 35], addOn: 2.5))
        let pref = MovePref(machine: machine)
        let now = try Fixed.now
        try await store.setMovePref(pref, exercise: Lifts.bench, now: now)
        #expect(try await store.read(Store.prefs)[Lifts.bench] == pref)
        #expect(try await store.facts(for: [Lifts.bench], day: Lab.today)[Lifts.bench]?.machine == machine)
        #expect(try await store.read { db in
            try String.fetchOne(db, sql: "SELECT typeof(machine) FROM move_pref")
        } == "text")
        let export = try JSONDecoder().decode(Export.self, from: await store.exportJSON(now: now))
        #expect(export.tables["move_pref"]?.first?.machine == machine)
        try await store.importAndroid(Data(#"{"id":"old","history":[]}"#.utf8), now: now, zone: Fixed.melbourne)
        #expect(try await store.read(Store.prefs)[Lifts.bench] == pref)
        try await store.deleteEverything()
        #expect(try await Fixed.count(store, "move_pref") == 0)
    }

    @Test func changingTheEffectiveStepRebuildsTheCachedBump() async throws {
        let store = try await Lifts.store()
        let now = try Fixed.now
        try await Lifts.finish(store, try Lifts.workout("a", at: Lifts.day(2), [(Lifts.bench, [Lifts.Set(60, 5, rpe: 7)])]))
        let five = try #require(Machine(unit: .kg, weights: [50, 55, 60, 65]))
        let ten = try #require(Machine(unit: .kg, weights: [50, 60, 70]))
        func bump() async throws -> Double? {
            try await store.facts(for: [Lifts.bench], day: Lab.today)[Lifts.bench]?.bumpKg
        }
        try await store.setMovePref(MovePref(weightStepKg: 1, machine: five), exercise: Lifts.bench, now: now)
        #expect(try await bump() == 5)
        try await store.setMovePref(MovePref(weightStepKg: 1, machine: ten), exercise: Lifts.bench, now: now)
        #expect(try await bump() == 10)
        try await store.setMovePref(MovePref(weightStepKg: 1), exercise: Lifts.bench, now: now)
        #expect(try await bump() == 1)
        try await store.setMovePref(MovePref(), exercise: Lifts.bench, now: now)
        #expect(try await bump() == 2.5)
        #expect(try await store.read(Store.prefs)[Lifts.bench] == nil)
        try await Lifts.matchesRebuild(store)
    }

    @Test func changingOnePartOfAPreferenceKeepsTheOthers() async throws {
        let store = try await Lifts.store()
        let now = try Fixed.now
        let machine = try #require(Machine(unit: .kg, weights: [50, 60]))
        try await store.updateMovePref(exercise: Lifts.bench, now: now) { $0.restSeconds = 45 }
        try await store.updateMovePref(exercise: Lifts.bench, now: now) { $0.machine = machine }
        #expect(try await store.read(Store.prefs)[Lifts.bench] == MovePref(restSeconds: 45, machine: machine))
        try await store.updateMovePref(exercise: Lifts.bench, now: now) { $0.machine = nil }
        #expect(try await store.read(Store.prefs)[Lifts.bench] == MovePref(restSeconds: 45))
    }

    @Test func oldValueBlobsDecodeWithoutMachines() throws {
        let pref = try JSONDecoder().decode(MovePref.self, from: Data(#"{"weightStepKg":2.5,"restSeconds":90}"#.utf8))
        #expect(pref.machine == nil)
        #expect(pref.stepKg == 2.5)
        let fact = Lab.fact("squat")
        let data = try JSONEncoder().encode(fact)
        let decoded = try JSONDecoder().decode(MoveFacts.self, from: data)
        #expect(decoded.machine == nil)
        #expect(decoded == fact)
    }
}
