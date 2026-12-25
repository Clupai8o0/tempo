import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Store: people, days and plans")
struct TrainingStoreTests {
    @Test("The person round-trips and updates keep when it was made")
    func person() async throws {
        let store = try await Fixed.store()
        var person = Fixed.person()
        person.unit = .lb
        person.kit = ["Dumbbell", "Seated setup"]
        person.pronouns = "they"
        try await store.updatePerson(person, now: Fixed.now.addingTimeInterval(60))
        let saved = person
        #expect(try await store.read(Store.person) == saved)
        let row = try await store.read { try PersonRow.live.fetchOne($0) }
        #expect(row?.createdAt == (try Fixed.now.epochMilliseconds))
        #expect(row?.updatedAt == (try Fixed.now.epochMilliseconds + 60_000))
        #expect(row?.ownerId == person.id)
    }

    @Test("Two goal changes on one day leave one row")
    func goals() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        #expect(try await store.read(Store.weekGoal) == 3)
        try await store.setWeekGoal(4, now: Fixed.at(2026, 3, 9, 8, in: zone), zone: zone)
        try await store.setWeekGoal(5, now: Fixed.at(2026, 3, 9, 23, in: zone), zone: zone)
        #expect(try await Fixed.count(store, "goal_change") == 1)
        try await store.setWeekGoal(2, now: Fixed.at(2026, 3, 10, 1, in: zone), zone: zone)
        #expect(try await Fixed.count(store, "goal_change") == 2)
        #expect(try await store.read(Store.weekGoal) == 2)
    }

    @Test("Editing a plan keeps line ids, order and typed pounds")
    func plans() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        let bench = PlanLine(
            id: "l1", exercise: "bench", reps: 5, weightKg: WeightUnit.lb.toKg(135),
            entered: EnteredWeight(value: 135, unit: .lb)
        )
        let plank = PlanLine(id: "l2", exercise: "plank")
        let curl = PlanLine(id: "l3", exercise: "curl", sets: 4)
        try await store.savePlan(Plan(id: "p", name: "Push", items: [bench, plank]), now: now)
        let edited = Plan(id: "p", name: "Push day", items: [curl, bench])
        try await store.savePlan(edited, now: now)
        let plans = try await store.read(Store.plans)
        #expect(plans == [edited])
        #expect(plans.first?.items.last?.entered?.value == 135)
        #expect(try await Fixed.count(store, "plan_item") == 3)
        #expect(try await Fixed.count(store, "plan_item", live: true) == 2)
    }

    @Test("Deleting a plan clears its week slots and the default")
    func deletePlan() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        try await store.savePlan(Plan(id: "p", name: "A", items: [PlanLine(id: "l", exercise: "bench")]), now: now)
        try await store.savePlan(Plan(id: "q", name: "B", items: []), now: now)
        try await store.setWeekSlot(weekday: 1, planId: "p", now: now)
        try await store.setWeekSlot(weekday: 3, planId: "p", now: now)
        try await store.setWeekSlot(weekday: 3, planId: "q", now: now)
        try await store.setWeekSlot(weekday: 5, planId: "q", now: now)
        try await store.setWeekSlot(weekday: 5, planId: nil, now: now)
        #expect(try await store.read(Store.week) == [1: "p", 3: "q"])
        var person = Fixed.person()
        person.defaultPlanId = "p"
        try await store.updatePerson(person, now: now)
        try await store.deletePlan(id: "p", now: now)
        #expect(try await store.read(Store.week) == [3: "q"])
        #expect(try await store.read(Store.person)?.defaultPlanId == nil)
        #expect(try await store.read(Store.plans).map(\.id) == ["q"])
        await #expect(throws: StoreError.notFound) {
            try await store.setWeekSlot(weekday: 2, planId: "p", now: now)
        }
    }

    @Test("Undoing a delete brings the same plan back, lines, days and default")
    func undoDeletePlan() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        let plan = Plan(id: "p", name: "A", items: [
            PlanLine(id: "l", exercise: "bench", weightKg: 60, entered: EnteredWeight(value: 60, unit: .kg)), PlanLine(id: "m", exercise: "plank"),
        ])
        try await store.savePlan(plan, now: now)
        try await store.setWeekSlot(weekday: 1, planId: "p", now: now)
        try await store.deletePlan(id: "p", now: now)
        // What the Undo button does.
        try await store.savePlan(plan, now: now)
        try await store.setWeekSlot(weekday: 1, planId: "p", now: now)
        var person = Fixed.person()
        person.defaultPlanId = "p"
        try await store.updatePerson(person, now: now)
        #expect(try await store.read(Store.plans) == [plan])
        #expect(try await store.read(Store.week) == [1: "p"])
        #expect(try await store.read(Store.person)?.defaultPlanId == "p")
        #expect(try await Fixed.count(store, "plan") == 1)
    }

    @Test("Day flags, hurt and breaks round-trip and clear")
    func days() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        let today = LocalDay(now, in: zone)
        try await store.updateDayFlag(now: now, zone: zone) { $0.easy = true }
        try await store.updateDayFlag(now: now, zone: zone) { $0.extraMoves.append("plank") }
        #expect(try await store.read { try Store.dayFlag($0, today: today) } == DayFlag(easy: true, extraMoves: ["plank"]))
        try await store.updateDayFlag(now: now, zone: zone) { $0.easy = false }
        #expect(try await store.read { try Store.dayFlag($0, today: today) } == DayFlag(extraMoves: ["plank"]))
        #expect(try await store.read { try Store.dayFlag($0, today: today + 1) } == DayFlag())
        #expect(try await Fixed.count(store, "day_flag") == 1)

        try await store.setHurt(Hurt(area: "knee", untilDay: today + 3), now: now)
        try await store.setHurt(Hurt(area: "wrist", untilDay: today), now: now)
        #expect(try await store.read { try Store.hurt($0, today: today) }?.area == "wrist")
        #expect(try await store.read { try Store.hurt($0, today: today + 1) } == nil)
        try await store.clearHurt(now: now)
        #expect(try await store.read { try Store.hurt($0, today: today) } == nil)

        try await store.startBreak(until: today + -1, now: now)
        #expect(try await store.read(Store.breakUntil) == today + -1)
        try await store.startBreak(until: today + 7, now: now)
        #expect(try await store.read(Store.breakUntil) == today + 7)
        try await store.endBreak(now: now)
        #expect(try await store.read(Store.breakUntil) == nil)
    }

    @Test("Custom moves keep their slug; preferences upsert and clear")
    func moves() async throws {
        let store = try await Fixed.store()
        let now = try Fixed.now
        let draft = Move(slug: "", name: "Sled", muscle: "legs", equipment: "machine", reps: 10, baseKg: 20, cues: ["Low"])
        var saved = try await store.saveCustomMove(draft, now: now)
        #expect(saved.slug.hasPrefix("custom-"))
        #expect(saved.kit.contains("No equipment") && !saved.kit.contains("Seated setup"))
        saved.fullName = "Sled push"
        let again = try await store.saveCustomMove(saved, now: now)
        #expect(again == saved)
        #expect(try await store.read(Store.customMoves) == [saved])
        try await store.deleteCustomMove(slug: saved.slug, now: now)
        #expect(try await store.read(Store.customMoves).isEmpty)
        #expect(try await store.read(Store.retiredMoves) == [saved])

        try await store.setMovePref(MovePref(weightStepKg: 1), exercise: "curl", now: now)
        try await store.setMovePref(MovePref(restSeconds: 45), exercise: "curl", now: now)
        #expect(try await store.read(Store.prefs) == ["curl": MovePref(restSeconds: 45)])
        try await store.setMovePref(MovePref(), exercise: "curl", now: now)
        #expect(try await store.read(Store.prefs).isEmpty)
    }
}
