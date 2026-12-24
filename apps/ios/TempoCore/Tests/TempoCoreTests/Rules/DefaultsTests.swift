import Testing
@testable import TempoCore

@Suite("Defaults fixtures")
struct DefaultsTests {
    struct Input: Decodable, Sendable {
        let move: MoveTraits
        let weight_step_override: RuleFixtures.Number?
        let rest_override: Int?
    }

    struct Output: Decodable, Sendable {
        let weight_step_kg: Double
        let rest_seconds: Int
    }

    @Test func defaults() throws {
        for c in try RuleFixtures.cases("defaults.json", Input.self, Output.self, count: 23) {
            let step = Defaults.weightStepKg(c.input.move, override: c.input.weight_step_override?.value)
            #expect(RuleFixtures.close(step, c.out.weight_step_kg), "\(c.name)")
            #expect(Defaults.restSeconds(c.input.move, override: c.input.rest_override) == c.out.rest_seconds, "\(c.name)")
        }
    }
}
