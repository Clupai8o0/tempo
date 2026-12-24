import Testing
@testable import TempoCore

@Suite("Weeks fixtures")
struct WeeksTests {
    struct Input: Decodable, Sendable {
        struct Session: Decodable, Sendable {
            let local_day: LocalDay
            let week_goal_then: Int?
        }

        let today: LocalDay
        let week_goal: Int
        let sessions: [Session]
    }

    struct Output: Decodable, Sendable {
        let week_start: LocalDay
        let trained_this_week: Int
        let weeks_trained: Int
        let back_at_it: Bool
        let week_goal_met_ever: Bool
        let days_since_last: Int?
    }

    @Test func weeks() throws {
        for c in try RuleFixtures.cases("weeks.json", Input.self, Output.self, count: 113) {
            let today = c.input.today
            let sessions = c.input.sessions.map { WeekSession(localDay: $0.local_day, weekGoalThen: $0.week_goal_then ?? 0) }
            #expect(today.weekStart == c.out.week_start, "\(c.name)")
            #expect(Weeks.trainedThisWeek(today: today, sessions: sessions) == c.out.trained_this_week, "\(c.name)")
            #expect(Weeks.weeksTrained(today: today, sessions: sessions) == c.out.weeks_trained, "\(c.name)")
            #expect(Weeks.backAtIt(sessions: sessions) == c.out.back_at_it, "\(c.name)")
            let met = Weeks.weekGoalMetEver(today: today, weekGoal: c.input.week_goal, sessions: sessions)
            #expect(met == c.out.week_goal_met_ever, "\(c.name)")
            #expect(Weeks.daysSinceLast(today: today, sessions: sessions) == c.out.days_since_last, "\(c.name)")
        }
    }
}
