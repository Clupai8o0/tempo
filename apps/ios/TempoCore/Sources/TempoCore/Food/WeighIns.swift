import Foundation

/// One weigh-in; `localDay` is its food day.
public struct WeighIn: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    /// UTC milliseconds.
    public var measuredAt: Int64
    public var localDay: LocalDay
    public var weightKg: Double
    public var deleted: Bool

    enum CodingKeys: String, CodingKey {
        case id, measuredAt = "measured_at", localDay = "local_day", weightKg = "weight_kg", deleted
    }

    public init(id: String, measuredAt: Int64, localDay: LocalDay, weightKg: Double, deleted: Bool = false) {
        self.id = id
        self.measuredAt = measuredAt
        self.localDay = localDay
        self.weightKg = weightKg
        self.deleted = deleted
    }
}

/// A point on the 7-day average line.
public struct TrendPoint: Sendable, Hashable {
    public var day: LocalDay
    public var kg: Double
}

/// Weigh-in rules. They never touch training numbers.
public enum WeighIns {
    /// What a typed or read weight must fall in.
    public static let validKg = 20.0...400.0

    /// Each day's weight: the latest `measuredAt`, then id, wins; deleted rows are skipped.
    public static func dayWeights(_ rows: [WeighIn]) -> [LocalDay: Double] {
        var days: [LocalDay: Double] = [:]
        for row in newestFirst(rows).reversed() {
            days[row.localDay] = row.weightKg
        }
        return days
    }

    /// For each day in the range, the mean of the day weights in the 7 days ending on it.
    /// A window with no weigh-in has no point.
    public static func trend(_ days: [LocalDay: Double], from: LocalDay, to: LocalDay) -> [TrendPoint] {
        guard from <= to else {
            return []
        }
        return (from.number...to.number).compactMap { number in
            let window = (number - 6...number).compactMap { days[LocalDay(number: $0)] }
            guard !window.isEmpty else {
                return nil
            }
            return TrendPoint(day: LocalDay(number: number), kg: window.reduce(0, +) / Double(window.count))
        }
    }

    /// The latest weigh-in minus the one nearest 7 days before it (5 to 9 days), to 0.1 kg.
    public static func weekChange(_ rows: [WeighIn], today: LocalDay) -> Double? {
        let sorted = newestFirst(rows)
        guard let latest = sorted.first(where: { $0.localDay <= today }) else {
            return nil
        }
        let nearby = sorted.filter { (5...9).contains(latest.localDay - $0.localDay) }
        // `min` keeps the first of equals, which is the newer weigh-in.
        guard let baseline = nearby.min(by: { abs(latest.localDay - $0.localDay - 7) < abs(latest.localDay - $1.localDay - 7) }) else {
            return nil
        }
        return roundHalfUp((latest.weightKg - baseline.weightKg) * 10) / 10
    }

    private static func newestFirst(_ rows: [WeighIn]) -> [WeighIn] {
        rows.filter { !$0.deleted }.sorted {
            $0.measuredAt != $1.measuredAt ? $0.measuredAt > $1.measuredAt : $0.id > $1.id
        }
    }
}
