import Testing
@testable import TempoCore

@Suite("RPE fixtures")
struct RpeTests {
    struct Input: Decodable, Sendable {
        let value: RuleFixtures.Number
    }

    struct Output: Decodable, Sendable {
        let snapped: Double?
    }

    @Test func rpe() throws {
        for c in try RuleFixtures.cases("rpe.json", Input.self, Output.self, count: 42) {
            let got = Rpe.snap(c.input.value.value)
            #expect(RuleFixtures.close(got.isNaN ? nil : got, c.out.snapped), "\(c.name)")
        }
    }
}
