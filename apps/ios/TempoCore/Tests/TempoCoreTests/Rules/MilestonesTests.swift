import Testing
@testable import TempoCore

@Suite("Milestones fixtures")
struct MilestonesTests {
    struct Input: Decodable, Sendable {
        struct Session: Decodable, Sendable {
            let local_day: LocalDay
            let week_goal_then: Int
            let exercises: [String]
            let volume_kg: Double
            let records: Int
        }

        let today: LocalDay
        let week_goal: Int
        let sessions: [Session]
    }

    struct Output: Decodable, Sendable {
        let met: [String]
    }

    @Test func milestones() throws {
        for c in try RuleFixtures.cases("milestones.json", Input.self, Output.self, count: 75) {
            let sessions = c.input.sessions.map {
                MilestoneSession(
                    localDay: $0.local_day, weekGoalThen: $0.week_goal_then, exercises: $0.exercises,
                    volumeKg: $0.volume_kg, records: $0.records
                )
            }
            let got = Milestones.met(today: c.input.today, weekGoal: c.input.week_goal, sessions: sessions)
            #expect(got.map(\.rawValue) == c.out.met, "\(c.name)")
        }
    }
}
