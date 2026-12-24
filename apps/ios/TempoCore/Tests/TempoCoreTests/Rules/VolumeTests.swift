import Testing
@testable import TempoCore

@Suite("Volume fixtures")
struct VolumeTests {
    struct Input: Decodable, Sendable {
        let moves: [MoveTraits]
        let sets: [RuleFixtures.Set]
    }

    struct Output: Decodable, Sendable {
        let volume_kg: Double
    }

    @Test func volume() throws {
        for c in try RuleFixtures.cases("volume.json", Input.self, Output.self, count: 50) {
            let moves = RuleFixtures.bySlug(c.input.moves)
            var total = 0.0
            for set in c.input.sets {
                let slug = try #require(set.exercise)
                let move = try #require(moves[slug])
                total += Volume.kg(set.fact, move: move)
            }
            #expect(RuleFixtures.close(total, c.out.volume_kg), "\(c.name)")
        }
    }
}
