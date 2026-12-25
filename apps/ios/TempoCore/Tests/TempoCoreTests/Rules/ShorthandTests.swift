import Testing
@testable import TempoCore

@Suite("Shorthand fixtures")
struct ShorthandTests {
    struct Input: Decodable, Sendable {
        let text: String
        let weighted: Bool
        let hold: Bool
    }

    struct Output: Decodable, Sendable {
        let sets: [RuleFixtures.Set]?
        let error: String?
    }

    @Test func shorthand() throws {
        for c in try RuleFixtures.cases("shorthand.json", Input.self, Output.self, count: 118) {
            switch Shorthand.parse(c.input.text, weighted: c.input.weighted, hold: c.input.hold) {
            case .success(let sets):
                #expect(c.out.error == nil, "\(c.name)")
                #expect(RuleFixtures.same(sets, c.out.sets ?? [], hold: c.input.hold), "\(c.name)")
            case .failure(let error):
                #expect(error.rawValue == c.out.error, "\(c.name)")
            }
        }
    }

    @Test("Pounds have their own weight limit")
    func pounds() throws {
        #expect((try? Shorthand.parse("600x5", weighted: true, hold: false).get()) == nil)
        let sets = try Shorthand.parse("600x5", weighted: true, hold: false, maxWeight: WeightUnit.lb.maxTyped).get()
        #expect(sets.map(\.weightKg) == [600] && sets.map(\.reps) == [5])
        #expect((try? Shorthand.parse("1200x5", weighted: true, hold: false, maxWeight: WeightUnit.lb.maxTyped).get()) == nil)
    }
}
