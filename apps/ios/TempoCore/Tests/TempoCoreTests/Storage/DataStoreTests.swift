import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Store: data in and out")
struct DataStoreTests {
    private struct Export: Decodable {
        struct Entry: Decodable {
            var id: String
            var entered_weight: Double?
            var has_photo: Bool?
            var kit: [String]?
        }
        var app: String
        var version: Int
        var exported_at: Int64
        var tables: [String: [Entry]]
    }

    private static func fill(_ store: Store) async throws {
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        try await store.setWeekGoal(4, now: now, zone: zone)
        let line = PlanLine(id: "l1", exercise: "bench", weightKg: 61.235, entered: EnteredWeight(value: 135, unit: .lb))
        try await store.savePlan(Plan(id: "p", name: "Push", items: [line, PlanLine(id: "l2", exercise: "plank")]), now: now)
        try await store.savePlan(Plan(id: "p", name: "Push", items: [line]), now: now)
        try await store.setWeekSlot(weekday: 1, planId: "p", now: now)
        try await store.updateDayFlag(now: now, zone: zone) { $0.easy = true }
        try await store.setHurt(Hurt(area: "knee", untilDay: LocalDay(now, in: zone)), now: now)
        try await store.startBreak(until: LocalDay(now, in: zone), now: now)
        let move = Move(slug: "", name: "Sled", muscle: "legs", equipment: "machine", reps: 10, baseKg: 0)
        try await store.saveCustomMove(move, now: now)
        try await store.setMovePref(MovePref(restSeconds: 60), exercise: "bench", now: now)
        try await store.addMeal(title: "Egg", breakdown: Fixed.meal(90), source: .typed, occurredAt: now, now: now, zone: zone)
        let gone = try await store.addMeal(
            title: "Gone", breakdown: Fixed.meal(1), source: .typed, occurredAt: now, now: now, zone: zone
        )
        try await store.deleteMeal(id: gone.id, now: now)
        try await store.addWeighIn(value: EnteredWeight(value: 160, unit: .lb), at: now, now: now, zone: zone)
        try await store.setTarget(kcal: 2000, byClinician: false, now: now, zone: zone)
        try await store.saveBody(BodyProfile(sex: .female, birthYear: 1990, heightCm: 170, weightKg: 65, activity: 1), now: now)
        try await Fixed.insertSession(store)
    }

    @Test("Export holds every live synced row and nothing deleted")
    func export() async throws {
        let store = try await Fixed.store()
        try await Self.fill(store)
        let data = try await store.exportJSON(now: Fixed.now)
        let export = try JSONDecoder().decode(Export.self, from: data)
        #expect(export.app == "tempo")
        #expect(export.version == 1)
        #expect(export.exported_at == (try Fixed.now.epochMilliseconds))
        #expect(Set(export.tables.keys) == Set(Schema.syncedTables))
        for name in Schema.syncedTables {
            let live = try await Fixed.count(store, name, live: true)
            #expect(live > 0, "\(name) is not covered")
            #expect(export.tables[name]?.count == live, "\(name)")
        }
        #expect(export.tables["plan_item"]?.map(\.id) == ["l1"])
        #expect(export.tables["plan_item"]?.first?.entered_weight == 135)
        #expect(export.tables["meal"]?.first?.has_photo == false)
        #expect(export.tables["person"]?.first?.kit == ["Full gym"])
    }

    @Test("A workout still going stays out of the export until it is finished")
    func exportOpen() async throws {
        let store = try await Lifts.store()
        let workout = try Lifts.workout("a", at: Lifts.day(2), [(Lifts.pushups, [Lifts.Set(0, 10)])])
        try await store.saveOpen(workout, now: Fixed.now)
        func counts() async throws -> [Int?] {
            let export = try JSONDecoder().decode(Export.self, from: await store.exportJSON(now: Fixed.now))
            return [export.tables["session"]?.count, export.tables["set"]?.count]
        }
        #expect(try await counts() == [0, 0])
        try await store.finishOpen(workout, at: Fixed.now)
        #expect(try await counts() == [1, 1])
    }

    @Test("Delete everything empties every table")
    func deleteEverything() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let pool = try DatabasePool(path: folder.appendingPathComponent("t.sqlite").path)
        let store = try await Fixed.store(AppDatabase(pool))
        try await Self.fill(store)
        try await store.deleteEverything()
        for name in Schema.syncedTables + Schema.localTables {
            #expect(try await Fixed.count(store, name) == 0, "\(name)")
        }
        try await store.createPerson(Fixed.person(id: "next"), now: Fixed.now)
    }

    @Test("One meal insert on disk stays under 5 ms")
    func mealSpeed() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let pool = try DatabasePool(path: folder.appendingPathComponent("t.sqlite").path)
        let store = try await Fixed.store(AppDatabase(pool))
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        let clock = ContinuousClock()
        var samples: [Duration] = []
        for _ in 0..<53 {
            let start = clock.now
            try await store.addMeal(title: "Egg", breakdown: Fixed.meal(90), source: .typed, occurredAt: now, now: now, zone: zone)
            samples.append(clock.now - start)
        }
        let median = samples.dropFirst(3).sorted()[25]
        #expect(median < .milliseconds(5), "median \(median)")
    }

    @Test("A deleted move of their own is exported while a set or a plan still names it")
    func exportDeletedMoves() async throws {
        let store = try await Lifts.store()
        var slugs: [String] = []
        for name in ["Sled", "Rope", "Tyre"] {
            let move = Move(slug: "", name: name, muscle: "legs", equipment: "machine", reps: 10, baseKg: 0)
            slugs.append(try await store.saveCustomMove(move, now: Fixed.now).slug)
        }
        try await store.finishOpen(Lifts.workout("a", at: Lifts.day(2), [(slugs[0], [Lifts.Set(0, 10)])]), at: Fixed.now)
        try await store.savePlan(Plan(id: "p", name: "Push", items: [PlanLine(id: "l", exercise: slugs[1])]), now: Fixed.now)
        for slug in slugs {
            try await store.deleteCustomMove(slug: slug, now: Fixed.now)
        }
        let export = try JSONDecoder().decode(MoveExport.self, from: await store.exportJSON(now: Fixed.now))
        #expect(Set(export.tables.custom_move.map(\.slug)) == Set(slugs.prefix(2)))
        #expect(export.tables.custom_move.allSatisfy { $0.deleted_at != nil })
    }

    private struct MoveExport: Decodable {
        struct Tables: Decodable {
            var custom_move: [Entry]
        }
        struct Entry: Decodable {
            var slug: String
            var deleted_at: Int64?
        }
        var tables: Tables
    }
}
