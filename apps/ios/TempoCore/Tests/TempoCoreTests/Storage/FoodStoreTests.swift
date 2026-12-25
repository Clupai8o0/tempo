import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Store: food")
struct FoodStoreTests {
    @Test func bodyWeightKeepsItsTenth() {
        #expect(EnteredWeight(body: 66.4, unit: .kg).kg == 66.4)
        let pounds = EnteredWeight(body: 146.3, unit: .lb)
        #expect(pounds.value == 146.3)
        #expect(WeightUnit.lb.bodyFromKg(pounds.kg) == 146.3)
    }

    @Test("A 3:59 am meal belongs to the night before; 4:00 am starts the day")
    func rollover() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        let late = try await store.addMeal(
            title: "Toast", breakdown: Fixed.meal(200), source: .typed,
            occurredAt: Fixed.at(2026, 3, 10, 3, 59, in: zone), now: now, zone: zone
        )
        let early = try await store.addMeal(
            title: "Oats", breakdown: Fixed.meal(300), source: .typed,
            occurredAt: Fixed.at(2026, 3, 10, 4, 0, in: zone), now: now, zone: zone
        )
        #expect(late.localDay.description == "2026-03-09")
        #expect(early.localDay.description == "2026-03-10")
        #expect(try await store.meals(on: late.localDay) == [late])
        let food = try await store.foodSnapshot(now: now, zone: zone)
        #expect(food.meals == [early])
        #expect(food.dayTotals == [late.localDay: 200, early.localDay: 300])
    }

    @Test("Photos are kept for live meals only, and an undone delete keeps its photo")
    func photoMeals() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        _ = try await store.addMeal(title: "Toast", breakdown: Fixed.meal(200), source: .typed, occurredAt: now, now: now, zone: zone)
        let photo = try await store.addMeal(
            title: "Curry", breakdown: Fixed.meal(600), source: .photo, occurredAt: now, hasPhoto: true, now: now, zone: zone
        )
        #expect(try await store.photoMealIds() == [photo.id])
        try await store.deleteMeal(id: photo.id, now: now)
        #expect(try await store.photoMealIds().isEmpty)
        try await store.restoreMeal(id: photo.id, now: now)
        #expect(try await store.photoMealIds() == [photo.id])
    }

    @Test("Daylight saving nights keep the wall-clock rule", arguments: [
        ("Australia/Melbourne", 2026, 4, 5), ("America/New_York", 2026, 3, 8), ("America/New_York", 2026, 11, 1),
    ])
    func daylightSaving(name: String, year: Int, month: Int, day: Int) async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.zone(name)
        let now = try Fixed.at(year, month, day, 12, in: zone)
        let night = try await store.addMeal(
            title: "Night", breakdown: Fixed.meal(1), source: .typed,
            occurredAt: Fixed.at(year, month, day, 3, 30, in: zone), now: now, zone: zone
        )
        let morning = try await store.addMeal(
            title: "Morning", breakdown: Fixed.meal(2), source: .typed,
            occurredAt: Fixed.at(year, month, day, 4, 0, in: zone), now: now, zone: zone
        )
        #expect(night.localDay == LocalDay(year: year, month: month, day: day) + -1)
        #expect(morning.localDay == LocalDay(year: year, month: month, day: day))
    }

    @Test("Meals update, delete, restore, clamp a future time and ignore a repeated request")
    func meals() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        var meal = try await store.addMeal(
            title: "Rice", breakdown: Fixed.meal(500, items: [MealItem(name: "rice", kcal: 500)]), source: .described,
            occurredAt: now.addingTimeInterval(3600), hasPhoto: true, clientRequestId: "r1", now: now, zone: zone
        )
        #expect(meal.occurredAt == now.epochMilliseconds)
        let retry = try await store.addMeal(
            title: "Rice", breakdown: Fixed.meal(500), source: .typed, occurredAt: now, clientRequestId: "r1",
            now: now, zone: zone
        )
        #expect(retry.id == meal.id)
        meal.title = "Fried rice"
        meal.breakdown.setTotal(650)
        meal.occurredAt = 0
        try await store.updateMeal(meal, now: now)
        meal.occurredAt = now.epochMilliseconds
        #expect(try await store.meals(on: meal.localDay) == [meal])
        try await store.deleteMeal(id: meal.id, now: now)
        #expect(try await store.meals(on: meal.localDay).isEmpty)
        try await store.restoreMeal(id: meal.id, now: now)
        #expect(try await store.meals(on: meal.localDay) == [meal])
        await #expect(throws: StoreError.notFound) { try await store.deleteMeal(id: "no", now: now) }
    }

    @Test("Repeats are one per title, newest first, at most 12, from 60 days")
    func repeats() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        let titles = ["Old egg", "Egg  roll", " egg roll "] + (1...12).map { "Meal \($0)" }
        for (index, title) in titles.enumerated() {
            let daysAgo = index == 0 ? 61 : titles.count - index
            try await store.addMeal(
                title: title, breakdown: Fixed.meal(index), source: .typed,
                occurredAt: now.addingTimeInterval(Double(-daysAgo) * 86_400), now: now, zone: zone
            )
        }
        let repeats = try await store.foodSnapshot(now: now, zone: zone).repeats
        #expect(repeats.map(\.title) == (1...12).reversed().map { "Meal \($0)" })
        for meal in repeats.prefix(2) {
            try await store.deleteMeal(id: meal.id, now: now)
        }
        let after = try await store.foodSnapshot(now: now, zone: zone).repeats
        #expect(after.map(\.title).suffix(1) == [" egg roll "])
        #expect(after.count == 11)
    }

    @Test("Weigh-ins keep what was typed and undo")
    func weighIns() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        let weighIn = try await store.addWeighIn(value: EnteredWeight(value: 135, unit: .lb), at: now, now: now, zone: zone)
        #expect(weighIn.weightKg == 61.235)
        let row = try await store.read { try WeighInRow.live.fetchOne($0) }
        #expect(row?.enteredWeight == 135)
        #expect(row?.enteredUnit == .lb)
        #expect(try await store.foodSnapshot(now: now, zone: zone).weighIns == [weighIn])
        try await store.deleteWeighIn(id: weighIn.id, now: now)
        #expect(try await store.foodSnapshot(now: now, zone: zone).weighIns.isEmpty)
        try await store.restoreWeighIn(id: weighIn.id, now: now)
        #expect(try await store.foodSnapshot(now: now, zone: zone).weighIns == [weighIn])
        await #expect(throws: StoreError.weightOutOfRange) {
            try await store.addWeighIn(value: EnteredWeight(value: 10, unit: .kg), at: now, now: now, zone: zone)
        }
    }

    @Test("Day weights go further back than the snapshot, and the last weigh-in of a day is the one that counts")
    func dayWeights() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.now
        let old = now.addingTimeInterval(-900 * 86_400)
        for (kg, at) in [(70.0, old), (66.0, now.addingTimeInterval(-3600)), (65.5, now)] {
            try await store.addWeighIn(value: EnteredWeight(body: kg, unit: .kg), at: at, now: now, zone: zone)
        }
        let gone = try await store.addWeighIn(value: EnteredWeight(body: 60, unit: .kg), at: now.addingTimeInterval(-5 * 86_400), now: now, zone: zone)
        try await store.deleteWeighIn(id: gone.id, now: now)
        #expect(try await store.foodSnapshot(now: now, zone: zone).weighIns.count == 2)
        #expect(try await store.dayWeights() == [FoodDay.day(of: old, in: zone): 70, FoodDay.day(of: now, in: zone): 65.5])
    }

    @Test("Targets replace within a day, clear from a day on, and the body upserts")
    func targets() async throws {
        let store = try await Fixed.store()
        let zone = try Fixed.melbourne
        let monday = try Fixed.at(2026, 3, 9, 12, in: zone)
        let tuesday = try Fixed.at(2026, 3, 10, 12, in: zone)
        try await store.setTarget(kcal: 2000, byClinician: false, now: monday, zone: zone)
        try await store.setTarget(kcal: 2100, byClinician: true, now: monday, zone: zone)
        #expect(try await Fixed.count(store, "food_target") == 1)
        let first = try await store.foodSnapshot(now: tuesday, zone: zone).target
        #expect(first == TargetRow(effectiveFrom: LocalDay(year: 2026, month: 3, day: 9), kcal: 2100, setByClinician: true))
        try await store.clearTarget(now: tuesday, zone: zone)
        #expect(try await store.foodSnapshot(now: tuesday, zone: zone).target == nil)
        #expect(try await store.foodSnapshot(now: monday, zone: zone).target?.kcal == 2100)
        // Cleared in Melbourne on Tuesday, set again in Honolulu, where it is still Monday.
        let honolulu = try #require(TimeZone(identifier: "Pacific/Honolulu"))
        try await store.setTarget(kcal: 1800, byClinician: false, now: tuesday.addingTimeInterval(3600), zone: honolulu)
        #expect(try await store.foodSnapshot(now: tuesday, zone: zone).target?.kcal == 1800)

        var body = BodyProfile(sex: .average, birthYear: 1990, heightCm: 175, weightKg: 70, activity: 2)
        try await store.saveBody(body, now: monday)
        body.goal = .lose
        body.pace = .gentle
        try await store.saveBody(body, now: tuesday)
        #expect(try await store.foodSnapshot(now: tuesday, zone: zone).body == body)
        #expect(try await Fixed.count(store, "body_profile") == 1)
        try await store.clearBody(now: tuesday)
        #expect(try await store.foodSnapshot(now: tuesday, zone: zone).body == nil)
        try await store.saveBody(body, now: tuesday)
        #expect(try await store.foodSnapshot(now: tuesday, zone: zone).body == body)
    }
}
