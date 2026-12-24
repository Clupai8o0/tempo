/// A session as the week rules see it. A goal of 0 means none was stored.
public struct WeekSession: Sendable {
    public var localDay: LocalDay
    public var weekGoalThen: Int

    public init(localDay: LocalDay, weekGoalThen: Int) {
        self.localDay = localDay
        self.weekGoalThen = weekGoalThen
    }
}

/// Weeks start on Monday.
public enum Weeks {
    /// Distinct days trained in today's week.
    public static func trainedThisWeek(today: LocalDay, sessions: [WeekSession]) -> Int {
        let start = today.weekStart
        return Set(sessions.lazy.filter { $0.localDay.weekStart == start }.map(\.localDay.number)).count
    }

    /// How many of the last `weeks` weeks, this one included, had a session.
    public static func weeksTrained(today: LocalDay, sessions: [WeekSession], weeks: Int = 12) -> Int {
        let start = today.weekStart
        let trained = Set(sessions.map { $0.localDay.weekStart.number })
        return (0..<max(0, weeks)).count { trained.contains(start.number - 7 * $0) }
    }

    /// True once any two sessions in a row were 14 or more days apart.
    public static func backAtIt(sessions: [WeekSession]) -> Bool {
        let days = sessions.map(\.localDay.number).sorted()
        return zip(days, days.dropFirst()).contains { $1 - $0 >= 14 }
    }

    /// True if any week reached its goal: this week the current goal, earlier weeks the newest stored one.
    public static func weekGoalMetEver(today: LocalDay, weekGoal: Int, sessions: [WeekSession]) -> Bool {
        var days: [Int: Set<Int>] = [:]
        var goals: [Int: Int] = [:]
        for session in sessions {
            let week = session.localDay.weekStart.number
            days[week, default: []].insert(session.localDay.number)
            if session.weekGoalThen != 0 {
                goals[week] = session.weekGoalThen
            }
        }
        let current = today.weekStart.number
        return days.contains { week, trained in
            trained.count >= (week == current ? weekGoal : goals[week] ?? weekGoal)
        }
    }

    /// Days from the latest session to today; nil with no sessions.
    public static func daysSinceLast(today: LocalDay, sessions: [WeekSession]) -> Int? {
        sessions.map(\.localDay).max().map { today - $0 }
    }
}
