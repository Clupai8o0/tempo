/// The eight milestones.
public enum Milestone: String, CaseIterable, Sendable {
    case first, firstpr, weekgoal, back, s10, s25, tonne, explorer
}

/// A session as the milestones see it.
public struct MilestoneSession: Sendable {
    public var localDay: LocalDay
    public var weekGoalThen: Int
    public var exercises: [String]
    public var volumeKg: Double
    public var records: Int

    public init(localDay: LocalDay, weekGoalThen: Int, exercises: [String], volumeKg: Double, records: Int) {
        self.localDay = localDay
        self.weekGoalThen = weekGoalThen
        self.exercises = exercises
        self.volumeKg = volumeKg
        self.records = records
    }
}

/// Which milestones the history has earned.
public enum Milestones {
    /// Every milestone met, in the order of `Milestone.allCases`.
    public static func met(today: LocalDay, weekGoal: Int, sessions: [MilestoneSession]) -> [Milestone] {
        Milestone.allCases.filter { isMet($0, today: today, weekGoal: weekGoal, sessions: sessions) }
    }

    static func isMet(_ milestone: Milestone, today: LocalDay, weekGoal: Int, sessions: [MilestoneSession]) -> Bool {
        var weeks: [WeekSession] {
            sessions.map { WeekSession(localDay: $0.localDay, weekGoalThen: $0.weekGoalThen) }
        }
        return switch milestone {
        case .first: !sessions.isEmpty
        case .firstpr: sessions.contains { $0.records > 0 }
        case .weekgoal: Weeks.weekGoalMetEver(today: today, weekGoal: weekGoal, sessions: weeks)
        case .back: Weeks.backAtIt(sessions: weeks)
        case .s10: sessions.count >= 10
        case .s25: sessions.count >= 25
        case .tonne: sessions.reduce(0) { $0 + $1.volumeKg } >= 10_000
        case .explorer: Set(sessions.flatMap(\.exercises)).count >= 5
        }
    }
}
