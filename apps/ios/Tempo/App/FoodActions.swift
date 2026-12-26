import Foundation
import TempoCore

/// Saving and undoing food, the same way from every screen.
extension AppModel {
    /// The longest name a meal keeps, as the server counts it.
    static let mealNameLimit = 120

    /// Logs a meal on a food day (today when nil), at this time of day, and offers to take it back.
    func logMeal(_ title: String, _ breakdown: Breakdown, source: MealSource, on day: LocalDay? = nil, photo: Data? = nil) {
        let now = Date()
        let when = day.map { FoodDay.instant(on: $0, now: now, in: .current) } ?? now
        let name = Self.mealName(title)
        #if FOOD_AI
        let photos = mealPhotos
        #endif
        change { [weak self] store in
            let meal = try await store.addMeal(
                title: name, breakdown: breakdown, source: source, occurredAt: when, hasPhoto: photo != nil, now: now, zone: .current
            )
            #if FOOD_AI
            if let photo {
                photos.keep(photo, for: meal.id)
            }
            #endif
            await self?.logged(meal)
        }
    }

    private func logged(_ meal: Meal) {
        Haptics.done()
        show(Toast(icon: "meal", title: "\(meal.title), \(Copy.grouped(meal.kcal)) kcal", note: "Logged", actionTitle: "Undo")) { [weak self] in
            self?.change { try await $0.deleteMeal(id: meal.id, now: Date()) }
        }
    }

    func deleteMeal(_ meal: Meal) {
        change { try await $0.deleteMeal(id: meal.id, now: Date()) }
        show(Toast(icon: "trash", title: "\(meal.title) deleted", actionTitle: "Undo")) { [weak self] in
            self?.change { try await $0.restoreMeal(id: meal.id, now: Date()) }
        }
    }

    func logWeight(_ value: EnteredWeight) {
        let now = Date()
        change { [weak self] store in
            let row = try await store.addWeighIn(value: value, at: now, now: now, zone: .current)
            await self?.weighed(row)
        }
    }

    private func weighed(_ row: WeighIn) {
        Haptics.done()
        show(Toast(icon: "scale", title: "\(BodyWords.full(row.weightKg, unit)) logged", actionTitle: "Undo")) { [weak self] in
            self?.change { try await $0.deleteWeighIn(id: row.id, now: Date()) }
        }
    }

    func deleteWeight(_ row: WeighIn) {
        change { try await $0.deleteWeighIn(id: row.id, now: Date()) }
        show(Toast(icon: "trash", title: "Weigh-in deleted", actionTitle: "Undo")) { [weak self] in
            self?.change { try await $0.restoreWeighIn(id: row.id, now: Date()) }
        }
    }

    /// Saves a daily number. Someone who was only tracking goes back to having a goal, or it would stay hidden.
    func saveTarget(_ kcal: Int, byClinician: Bool, body: BodyProfile? = nil) {
        var person = body ?? app.food.body
        if person?.goal == .track {
            person?.goal = .keep
            person?.pace = nil
        }
        let saved = person == app.food.body ? nil : person
        change { store in
            let now = Date()
            if let saved {
                try await store.saveBody(saved, now: now)
            }
            try await store.setTarget(kcal: kcal, byClinician: byClinician, now: now, zone: .current)
        }
        show(Toast(icon: "target", title: "\(Copy.grouped(kcal)) kcal a day", note: "Going over never costs you anything"))
    }

    /// No daily number, just the log.
    func justTrack(body: BodyProfile? = nil) {
        let old = app.food
        var person = body ?? old.body
        person?.goal = .track
        person?.pace = nil
        let saved = person
        change { store in
            let now = Date()
            if let saved {
                try await store.saveBody(saved, now: now)
            }
            try await store.clearTarget(now: now, zone: .current)
        }
        guard let target = old.target else {
            show(Toast(icon: "meal", title: "Just tracking", note: "No daily number"))
            return
        }
        show(Toast(icon: "meal", title: "Just tracking", note: "No daily number", actionTitle: "Undo")) { [weak self] in
            self?.change { store in
                let now = Date()
                if let body = old.body {
                    try await store.saveBody(body, now: now)
                } else {
                    try await store.clearBody(now: now)
                }
                try await store.setTarget(kcal: target.kcal, byClinician: target.setByClinician, now: now, zone: .current)
            }
        }
    }

    /// An untitled meal is stored as "Meal", as the server does.
    static func mealName(_ text: String) -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? "Meal" : Meals.cut(clean, to: mealNameLimit)
    }
}

/// Whole calories typed into a field.
enum KcalText {
    /// Digits only, at most five.
    static func clean(_ text: String) -> String {
        String(text.filter { ("0"..."9").contains($0) }.prefix(5))
    }

    static func meal(_ text: String) -> Int? {
        Int(text).flatMap { Meals.kcalRange.contains($0) ? $0 : nil }
    }
}
