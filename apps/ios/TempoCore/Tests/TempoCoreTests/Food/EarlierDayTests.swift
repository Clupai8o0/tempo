import Foundation
import Testing
@testable import TempoCore

@Suite("Food: earlier days and running totals")
struct EarlierDayTests {
    @Test("An earlier day keeps the time of day")
    func sameTime() throws {
        let zone = try Fixed.melbourne
        let now = try Fixed.at(2026, 3, 10, 19, in: zone)
        let monday = LocalDay(year: 2026, month: 3, day: 9)
        #expect(FoodDay.instant(on: monday, now: now, in: zone) == (try Fixed.at(2026, 3, 9, 19, in: zone)))
        #expect(FoodDay.instant(on: monday + 1, now: now, in: zone) == now)
    }

    @Test("Every hour of the days around a clock change lands on the day asked for", arguments: [
        ("Europe/Athens", 2026, 3, 29), ("Europe/Athens", 2026, 10, 25), ("Australia/Melbourne", 2026, 4, 5),
        ("Australia/Melbourne", 2026, 10, 4), ("America/New_York", 2026, 3, 8),
    ])
    func clockChanges(name: String, year: Int, month: Int, day: Int) throws {
        let zone = try #require(TimeZone(identifier: name))
        let start = try Fixed.at(year, month, day, 0, in: zone)
        for halfHour in 0..<144 {
            let now = start.addingTimeInterval(Double(halfHour) * 1800)
            let today = FoodDay.day(of: now, in: zone)
            for back in 0...3 {
                let instant = FoodDay.instant(on: today + -back, now: now, in: zone)
                #expect(FoodDay.day(of: instant, in: zone) == today + -back, "\(name) \(now) \(back)")
            }
        }
    }

    @Test("A line passing through nothing or too much leaves the total where it should be")
    func runningTotal() {
        let start = [MealItem(name: "Rice", kcal: 300), MealItem(name: "Egg", kcal: 90)]
        let total = RunningTotal(250, parts: start)
        #expect(total.kcal(parts: start) == 250)
        #expect(total.kcal(parts: [MealItem(name: "Rice", kcal: 0), start[1]]) == 0)
        #expect(total.kcal(parts: [MealItem(name: "Rice", kcal: 310), start[1]]) == 260)
        #expect(total.kcal(parts: start + Array(repeating: MealItem(name: "Oil", kcal: 5000), count: 2)) == Meals.kcalRange.upperBound)
        #expect(total.kcal(parts: start, answers: 120) == 370)
        #expect(RunningTotal(370, parts: start, answers: 120).kcal(parts: start) == 250)
    }
}
