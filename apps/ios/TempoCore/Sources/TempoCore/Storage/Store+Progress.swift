import Foundation
import GRDB

/// Where one loaded move started and where it is now, over a stretch of weeks.
public struct LiftTrend: Sendable, Hashable, Identifiable {
    public var exercise: String
    public var firstDay: LocalDay
    public var firstKg: Double
    public var lastDay: LocalDay
    public var lastKg: Double

    public init(exercise: String, firstDay: LocalDay, firstKg: Double, lastDay: LocalDay, lastKg: Double) {
        self.exercise = exercise
        self.firstDay = firstDay
        self.firstKg = firstKg
        self.lastDay = lastDay
        self.lastKg = lastKg
    }

    public var id: String { exercise }
    public var gainKg: Double { lastKg - firstKg }
}

/// What Progress shows on top of the session list.
public struct ProgressFacts: Sendable, Hashable {
    /// Loaded moves that went up between their first and latest session of the last 12 weeks, biggest rise first.
    public var trends: [LiftTrend]
    /// Sets of each move in the last 28 days.
    public var sets: [String: Int]

    public init(trends: [LiftTrend] = [], sets: [String: Int] = [:]) {
        self.trends = trends
        self.sets = sets
    }
}

extension Store {
    /// The move that went up the most in one week, against its session before that week.
    public func biggestJump(week: LocalDay) async throws -> LiftTrend? {
        let catalogue = catalogue
        return try await read { db in
            let tops = try Self.tops(db, where: """
                w.local_day < ? AND s.exercise IN (
                    SELECT i.exercise FROM "set" i JOIN session v ON v.id = i.session_id
                    WHERE v.local_day >= ? AND v.local_day < ? AND i.deleted_at IS NULL AND v.deleted_at IS NULL)
                """, arguments: [(week + 7).description, week.description, (week + 7).description])
            let assisted = try Self.assisted(db, catalogue)
            var before: [String: Top] = [:]
            var during: [String: Top] = [:]
            for top in tops where !assisted.contains(top.exercise) {
                if top.day < week {
                    before[top.exercise] = top
                } else if top.kg > during[top.exercise]?.kg ?? 0 {
                    during[top.exercise] = top
                }
            }
            return during.values.compactMap { top in
                before[top.exercise].map {
                    LiftTrend(exercise: top.exercise, firstDay: $0.day, firstKg: $0.kg, lastDay: top.day, lastKg: top.kg)
                }
            }
            .filter { $0.gainKg > 0 }
            .max { ($0.gainKg, $1.exercise) < ($1.gainKg, $0.exercise) }
        }
    }

    static func progress(_ db: Database, today: LocalDay, _ catalogue: Catalogue) throws -> ProgressFacts {
        let from = today.weekStart + -77
        let assisted = try assisted(db, catalogue)
        var trends: [String: LiftTrend] = [:]
        for top in try tops(db, where: "w.local_day >= ?", arguments: [from.description]) where !assisted.contains(top.exercise) {
            if trends[top.exercise] == nil {
                trends[top.exercise] = LiftTrend(exercise: top.exercise, firstDay: top.day, firstKg: top.kg, lastDay: top.day, lastKg: top.kg)
            } else {
                trends[top.exercise]?.lastDay = top.day
                trends[top.exercise]?.lastKg = top.kg
            }
        }
        var sets: [String: Int] = [:]
        let counted = try Row.fetchCursor(db, sql: """
            SELECT s.exercise, COUNT(*) FROM session w JOIN "set" s ON s.session_id = w.id
            WHERE w.local_day > ? AND w.ended_at IS NOT NULL AND w.deleted_at IS NULL AND s.deleted_at IS NULL
            GROUP BY s.exercise
            """, arguments: [(today + -28).description])
        while let row = try counted.next() {
            sets[row[0]] = row[1]
        }
        return ProgressFacts(
            trends: trends.values.filter { $0.gainKg > 0 }.sorted { ($0.gainKg, $1.exercise) > ($1.gainKg, $0.exercise) }, sets: sets
        )
    }

    private struct Top {
        var exercise: String
        var day: LocalDay
        var kg: Double
    }

    /// The heaviest set of each move in each session that counts, oldest first.
    private static func tops(_ db: Database, where condition: String, arguments: StatementArguments) throws -> [Top] {
        try Row.fetchAll(db, sql: """
            SELECT s.exercise, w.local_day, MAX(s.weight_kg) FROM session w JOIN "set" s ON s.session_id = w.id
            WHERE w.ended_at IS NOT NULL AND w.quiet = 0 AND w.deleted_at IS NULL AND s.deleted_at IS NULL AND s.weight_kg > 0 AND \(condition)
            GROUP BY w.id, s.exercise ORDER BY w.local_day, w.started_at, w.id
            """, arguments: arguments
        ).map { Top(exercise: $0[0], day: try storedDay($0[1]), kg: $0[2]) }
    }

    /// On an assisted move more weight is more help, so a rise there is not a gain.
    private static func assisted(_ db: Database, _ catalogue: Catalogue) throws -> Set<String> {
        let own = try String.fetchAll(db, sql: "SELECT slug FROM custom_move WHERE assisted = 1")
        return Set(catalogue.moves.filter(\.assisted).map(\.slug)).union(own)
    }
}
