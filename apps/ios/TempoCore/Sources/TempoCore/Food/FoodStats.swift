import Foundation

/// The facts about a saved meal that the day totals need.
public struct FoodMeal: Codable, Sendable, Hashable {
    public var localDay: LocalDay
    public var kcal: Int
    public var deleted: Bool

    enum CodingKeys: String, CodingKey {
        case localDay = "local_day", kcal, deleted
    }

    public init(localDay: LocalDay, kcal: Int, deleted: Bool = false) {
        self.localDay = localDay
        self.kcal = kcal
        self.deleted = deleted
    }
}

/// Totals for the Home card and Progress. Rewards never read these.
public enum FoodStats {
    /// Calories per food day; a day with no live meal has no entry.
    public static func dayTotals(_ meals: [FoodMeal]) -> [LocalDay: Int] {
        var totals: [LocalDay: Int] = [:]
        for meal in meals where !meal.deleted {
            totals[meal.localDay, default: 0] += meal.kcal
        }
        return totals
    }

    /// Target minus eaten, below zero when over; nil without a target or while just tracking.
    public static func leftToday(eaten: Int, target: Int?, goal: FoodGoal?) -> Int? {
        guard goal != .track, let target else {
            return nil
        }
        return target - eaten
    }

    /// The mean daily total in the range, skipping days with no meals; nil if there are none.
    public static func average(_ totals: [LocalDay: Int], from: LocalDay, to: LocalDay) -> Double? {
        let inside = totals.filter { $0.key >= from && $0.key <= to }.map(\.value)
        guard !inside.isEmpty else {
            return nil
        }
        return Double(inside.reduce(0, +)) / Double(inside.count)
    }
}
