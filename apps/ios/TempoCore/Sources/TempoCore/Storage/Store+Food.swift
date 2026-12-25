import Foundation
import GRDB

extension Store {
    /// Logs a meal. A time ahead of now becomes now, and a repeated request id returns the first meal.
    @discardableResult
    public func addMeal(
        title: String, breakdown: Breakdown, source: MealSource, occurredAt: Date, hasPhoto: Bool = false,
        clientRequestId: String? = nil, now: Date, zone: TimeZone
    ) async throws -> Meal {
        let instant = FoodDay.notAhead(occurredAt, now: now)
        return try await write(now: now) { write in
            if let clientRequestId,
               let old = try MealRow.filter(Column("client_request_id") == clientRequestId).fetchOne(write.db) {
                return try old.value()
            }
            let id = write.newId()
            let meal = Meal(
                id: id, occurredAt: instant.epochMilliseconds, localDay: FoodDay.day(of: instant, in: zone),
                title: title, breakdown: breakdown, source: source, hasPhoto: hasPhoto
            )
            var row = MealRow(
                id: id, occurredAt: meal.occurredAt, timeZone: zone.identifier, localDay: meal.localDay.description,
                title: "", kcal: 0, estimateKcal: 0, items: [], questions: [], answers: [], source: source,
                clientRequestId: clientRequestId ?? id, hasPhoto: false
            )
            row.apply(meal)
            try write.put(row)
            return meal
        }
    }

    /// Changes a meal's title, lines and number; when it happened stays.
    public func updateMeal(_ meal: Meal, now: Date) async throws {
        try await write(now: now) { write in
            guard var row = try MealRow.live.filter(Column("id") == meal.id).fetchOne(write.db) else {
                throw StoreError.notFound
            }
            row.apply(meal)
            try write.put(row)
        }
    }

    /// Removes a meal.
    public func deleteMeal(id: String, now: Date) async throws {
        try await write(now: now) { try $0.setDeleted(MealRow.self, id: id, true) }
    }

    /// Undoes a removal.
    public func restoreMeal(id: String, now: Date) async throws {
        try await write(now: now) { try $0.setDeleted(MealRow.self, id: id, false) }
    }

    /// Meals that still have a photo on this phone, so photos of removed ones can go.
    public func photoMealIds() async throws -> Set<String> {
        try await read { db in
            try String.fetchSet(db, MealRow.live.filter(Column("has_photo") == true).select(Column("id")))
        }
    }

    /// One food day's meals, newest first.
    public func meals(on day: LocalDay) async throws -> [Meal] {
        try await read { try Self.meals($0, on: day) }
    }

    /// Logs a weight, keeping it exactly as typed.
    @discardableResult
    public func addWeighIn(value: EnteredWeight, at: Date, now: Date, zone: TimeZone) async throws -> WeighIn {
        guard WeighIns.validKg.contains(value.kg) else {
            throw StoreError.weightOutOfRange
        }
        let instant = FoodDay.notAhead(at, now: now)
        return try await write(now: now) { write in
            let row = WeighInRow(
                id: write.newId(), measuredAt: instant.epochMilliseconds, timeZone: zone.identifier,
                localDay: FoodDay.day(of: instant, in: zone).description, weightKg: value.kg,
                enteredWeight: value.value, enteredUnit: value.unit, source: "typed"
            )
            try write.put(row)
            return try row.value()
        }
    }

    /// Removes a weigh-in.
    public func deleteWeighIn(id: String, now: Date) async throws {
        try await write(now: now) { try $0.setDeleted(WeighInRow.self, id: id, true) }
    }

    /// Undoes a removal.
    public func restoreWeighIn(id: String, now: Date) async throws {
        try await write(now: now) { try $0.setDeleted(WeighInRow.self, id: id, false) }
    }

    /// The daily calorie number from this food day on.
    public func setTarget(kcal: Int, byClinician: Bool, now: Date, zone: TimeZone) async throws {
        try await saveTarget(kcal: kcal, byClinician: byClinician, now: now, zone: zone)
    }

    /// No calorie number from this food day on; earlier days keep theirs.
    public func clearTarget(now: Date, zone: TimeZone) async throws {
        try await saveTarget(kcal: nil, byClinician: false, now: now, zone: zone)
    }

    private func saveTarget(kcal: Int?, byClinician: Bool, now: Date, zone: TimeZone) async throws {
        let day = FoodDay.day(of: now, in: zone).description
        try await write(now: now) { write in
            let old = try FoodTargetRow.live.filter(Column("effective_from") == day).fetchOne(write.db)
            // Flying west can make today earlier than the last change, which would then take over again.
            try write.delete(FoodTargetRow.self, where: Column("effective_from") > day)
            try write.put(FoodTargetRow(
                id: old?.id ?? write.newId(), effectiveFrom: day, kcal: kcal, setByClinician: byClinician
            ))
        }
    }

    /// Saves the body answers.
    public func saveBody(_ body: BodyProfile, now: Date) async throws {
        try await write(now: now) { write in
            let old = try BodyProfileRow.live.fetchOne(write.db)
            try write.put(BodyProfileRow(id: old?.id ?? write.newId(), body: body))
        }
    }

    /// Forgets the body answers.
    public func clearBody(now: Date) async throws {
        try await write(now: now) { try $0.delete(BodyProfileRow.self, where: Column("deleted_at") == nil) }
    }

    /// Everything the food screens show.
    public func foodSnapshot(now: Date, zone: TimeZone) async throws -> FoodSnapshot {
        try await read { try Self.foodSnapshot($0, now: now, zone: zone) }
    }

    static func foodSnapshot(_ db: Database, now: Date, zone: TimeZone) throws -> FoodSnapshot {
        let today = FoodDay.day(of: now, in: zone)
        // Totals and repeats need two months of titles and numbers, but only a few meals need their breakdowns decoded.
        let recent = try Row.fetchAll(
            db, sql: """
                SELECT id, local_day, title, kcal FROM meal WHERE deleted_at IS NULL AND local_day >= ?
                ORDER BY occurred_at DESC, id DESC
                """, arguments: [(today + -59).description]
        )
        let totals = FoodStats.dayTotals(try recent.map { FoodMeal(localDay: try storedDay($0["local_day"]), kcal: $0["kcal"]) })
        let again = repeats(recent.map { (id: $0["id"], title: $0["title"]) })
        return FoodSnapshot(
            day: today, target: try target(db, on: today), body: try BodyProfileRow.live.fetchOne(db)?.value,
            meals: try meals(db, on: today), dayTotals: totals, weighIns: try weighIns(db, since: today + -399),
            repeats: try mealsNewestFirst(MealRow.live.filter(again.contains(Column("id"))), db)
        )
    }

    private static func meals(_ db: Database, on day: LocalDay) throws -> [Meal] {
        try mealsNewestFirst(MealRow.live.filter(Column("local_day") == day.description), db)
    }

    private static func mealsNewestFirst(_ request: QueryInterfaceRequest<MealRow>, _ db: Database) throws -> [Meal] {
        try request.order(Column("occurred_at").desc, Column("id").desc).fetchAll(db).map { try $0.value() }
    }

    private static func target(_ db: Database, on day: LocalDay) throws -> TargetRow? {
        let rows = FoodTargetRow.live.filter(Column("effective_from") <= day.description)
        return try rows.order(Column("effective_from").desc).fetchOne(db)?.value()
    }

    /// The day weight of every day with a weigh-in, all the way back: a picture can be older than what the snapshot holds.
    public func dayWeights() async throws -> [LocalDay: Double] {
        try await read { db in
            WeighIns.dayWeights(try Self.weighIns(db, since: LocalDay(year: 1900, month: 1, day: 1)))
        }
    }

    private static func weighIns(_ db: Database, since day: LocalDay) throws -> [WeighIn] {
        // Plain rows: a year of weigh-ins through Codable takes most of a screen's time.
        try Row.fetchAll(
            db, sql: """
                SELECT id, measured_at, local_day, weight_kg FROM weigh_in WHERE deleted_at IS NULL AND local_day >= ?
                ORDER BY measured_at, id
                """, arguments: [day.description]
        ).map { WeighIn(id: $0["id"], measuredAt: $0["measured_at"], localDay: try storedDay($0["local_day"]), weightKg: $0["weight_kg"]) }
    }

    /// The ids of up to 12 meals, one per title whatever its case or spacing.
    private static func repeats(_ newestFirst: [(id: String, title: String)]) -> [String] {
        var seen: Set<String> = []
        var ids: [String] = []
        for meal in newestFirst where ids.count < 12 {
            let key = meal.title.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if seen.insert(key).inserted {
                ids.append(meal.id)
            }
        }
        return ids
    }
}
