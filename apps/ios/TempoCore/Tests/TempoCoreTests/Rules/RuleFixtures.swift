import Testing
@testable import TempoCore

/// Shared decoding and comparing for the rule replays.
enum RuleFixtures {
    struct Case<In: Decodable & Sendable, Out: Decodable & Sendable>: Decodable, Sendable {
        let name: String
        let input: In
        let out: Out

        enum CodingKeys: String, CodingKey {
            case name, input = "in", out
        }
    }

    struct File<In: Decodable & Sendable, Out: Decodable & Sendable>: Decodable {
        let cases: [Case<In, Out>]
    }

    static func cases<In: Decodable & Sendable, Out: Decodable & Sendable>(
        _ file: String, _: In.Type, _: Out.Type, count: Int
    ) throws -> [Case<In, Out>] {
        let cases = try Fixtures.load(File<In, Out>.self, file).cases
        #expect(cases.count == count, "\(file)")
        return cases
    }

    /// A number, or one of the strings the fixtures use for values JSON cannot hold.
    struct Number: Decodable, Sendable {
        let value: Double

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Double.self) {
                value = number
                return
            }
            switch try container.decode(String.self) {
            case "NaN": value = .nan
            case "Infinity": value = .infinity
            case "-Infinity": value = -.infinity
            default: throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a number")
            }
        }
    }

    /// A fixture set: holds carry `hold_seconds` where the rules carry reps.
    struct Set: Decodable, Sendable {
        let fact: SetFact
        let isHold: Bool
        let id: String?
        let exercise: String?
        let seq: Int?

        enum CodingKeys: String, CodingKey {
            case weight = "weight_kg", reps, hold = "hold_seconds", rpe, id, exercise, seq
        }

        init(from decoder: any Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            let hold = try values.decodeIfPresent(Int.self, forKey: .hold)
            isHold = hold != nil
            fact = SetFact(
                weightKg: try values.decode(Double.self, forKey: .weight),
                reps: try hold ?? values.decode(Int.self, forKey: .reps),
                rpe: try values.decodeIfPresent(Double.self, forKey: .rpe)
            )
            id = try values.decodeIfPresent(String.self, forKey: .id)
            exercise = try values.decodeIfPresent(String.self, forKey: .exercise)
            seq = try values.decodeIfPresent(Int.self, forKey: .seq)
        }
    }

    static func bySlug(_ moves: [MoveTraits]) -> [String: MoveTraits] {
        Dictionary(uniqueKeysWithValues: moves.map { ($0.slug, $0) })
    }

    static func close(_ a: Double?, _ b: Double?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a?, b?): abs(a - b) <= 0.000001
        default: false
        }
    }

    static func close(_ a: [String: Double], _ b: [String: Double]) -> Bool {
        a.count == b.count && a.allSatisfy { close($0.value, b[$0.key]) }
    }

    static func same(_ a: LiftRecord?, _ b: LiftRecord) -> Bool {
        guard let a else {
            return false
        }
        return a.count == b.count && a.mostReps == b.mostReps && a.mostRepsNoLoad == b.mostRepsNoLoad
            && a.longestHoldSeconds == b.longestHoldSeconds && close(a.heaviestKg, b.heaviestKg)
            && close(a.bestE1rm, b.bestE1rm) && a.repsAtWeight.count == b.repsAtWeight.count
            && zip(a.repsAtWeight, b.repsAtWeight).allSatisfy { close($0.weightKg, $1.weightKg) && $0.reps == $1.reps }
    }

    static func same(_ sets: [SetFact], _ expected: [Set], hold: Bool) -> Bool {
        sets.count == expected.count && zip(sets, expected).allSatisfy {
            close($0.weightKg, $1.fact.weightKg) && $0.reps == $1.fact.reps && close($0.rpe, $1.fact.rpe) && $1.isHold == hold
        }
    }

    static func names(_ kinds: [RecordKind]) -> [String] {
        kinds.map { $0.rawValue.lowercased() }
    }
}
