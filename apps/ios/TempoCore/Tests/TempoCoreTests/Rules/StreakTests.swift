import Testing
@testable import TempoCore

@Suite("Streak fixtures")
struct StreakTests {
    struct Input: Decodable, Sendable {
        let today: LocalDay
        let week_goal: Int
        let week_plan_days: [Int]
        let break_until: LocalDay?
        let session_days: [LocalDay]
    }

    struct Output: Decodable, Sendable {
        let count: Int
        let missed_last: Bool
        let keep_by: LocalDay?
    }

    @Test func streak() throws {
        for c in try RuleFixtures.cases("streak.json", Input.self, Output.self, count: 170) {
            let got = Streak.state(
                today: c.input.today, weekGoal: c.input.week_goal, weekPlanDays: c.input.week_plan_days,
                breakUntil: c.input.break_until, sessionDays: c.input.session_days
            )
            #expect(got == StreakState(count: c.out.count, missedLast: c.out.missed_last, keepBy: c.out.keep_by), "\(c.name)")
        }
    }
}
