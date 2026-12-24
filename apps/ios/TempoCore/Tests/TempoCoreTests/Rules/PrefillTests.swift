import Testing
@testable import TempoCore

@Suite("Prefill fixtures")
struct PrefillTests {
    struct Input: Decodable, Sendable {
        let move: MoveTraits
        let item: PlannedSets
        let last_sets: [RuleFixtures.Set]
        let best_kg: Double?
        let next_bump_kg: Double?
        let quiet_day: Bool
    }

    struct Output: Decodable, Sendable {
        let sets: [RuleFixtures.Set]
    }

    @Test func prefill() throws {
        for c in try RuleFixtures.cases("prefill.json", Input.self, Output.self, count: 100) {
            let got = Prefill.sets(
                move: c.input.move, item: c.input.item, lastSets: c.input.last_sets.map(\.fact),
                bestKg: c.input.best_kg, nextBumpKg: c.input.next_bump_kg, quietDay: c.input.quiet_day
            )
            #expect(RuleFixtures.same(got, c.out.sets, hold: c.input.move.hold), "\(c.name)")
        }
    }

    @Test("An easy day never makes a light weight heavier, or nothing")
    func lightEasyDay() {
        let curl = MoveTraits(slug: "curl", equipment: "Dumbbell", baseKg: 4, reps: 10)
        for (last, eased) in [(1.0, 1.0), (2.0, 2.0), (4.0, 2.5), (20.0, 17.5)] {
            let sets = Prefill.sets(
                move: curl, item: PlannedSets(sets: 1), lastSets: [SetFact(weightKg: last, reps: 10)], bestKg: nil, nextBumpKg: nil, quietDay: true
            )
            #expect(sets.map(\.weightKg) == [eased], "\(last)")
        }
    }
}
