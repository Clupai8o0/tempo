import Testing
@testable import TempoCore

@Suite("Bump fixtures")
struct BumpsTests {
    struct Input: Decodable, Sendable {
        struct Block: Decodable, Sendable {
            let exercise: String
            let sets: [RuleFixtures.Set]
        }

        let feel: String
        let moves: [MoveTraits]
        let weight_steps: [String: Double]
        let blocks: [Block]
    }

    struct Output: Decodable, Sendable {
        let bumps: [String: Double]
    }

    @Test func bumps() throws {
        for c in try RuleFixtures.cases("bump.json", Input.self, Output.self, count: 78) {
            let got = Bumps.next(
                feel: c.input.feel, moves: RuleFixtures.bySlug(c.input.moves), weightSteps: c.input.weight_steps,
                blocks: c.input.blocks.map { BumpBlock(exercise: $0.exercise, sets: $0.sets.map(\.fact)) }
            )
            #expect(RuleFixtures.close(got, c.out.bumps), "\(c.name)")
        }
    }
}
