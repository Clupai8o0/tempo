import Testing
@testable import TempoCore

@Suite("Records fixtures")
struct RecordsTests {
    struct E1rmIn: Decodable, Sendable {
        let weight_kg: RuleFixtures.Number
        let reps: Int
    }

    struct E1rmOut: Decodable, Sendable {
        let e1rm: Double?
    }

    struct JudgeIn: Decodable, Sendable {
        let move: MoveTraits
        let earlier: [RuleFixtures.Set]
        let set: RuleFixtures.Set
    }

    struct JudgeOut: Decodable, Sendable {
        let kinds: [String]
        let records: LiftRecord
    }

    @Test func e1rm() throws {
        for c in try RuleFixtures.cases("e1rm.json", E1rmIn.self, E1rmOut.self, count: 72) {
            let got = Records.e1rm(weightKg: c.input.weight_kg.value, reps: c.input.reps)
            #expect(RuleFixtures.close(got, c.out.e1rm), "\(c.name)")
        }
    }

    @Test func judgeSet() throws {
        for c in try RuleFixtures.cases("judge_set.json", JudgeIn.self, JudgeOut.self, count: 336) {
            let record = LiftRecord(sets: c.input.earlier.map(\.fact))
            let kinds = Records.judge(c.input.set.fact, move: c.input.move, against: record)
            #expect(RuleFixtures.names(kinds) == c.out.kinds, "\(c.name)")
            #expect(RuleFixtures.same(record, c.out.records), "\(c.name)")
        }
    }
}
