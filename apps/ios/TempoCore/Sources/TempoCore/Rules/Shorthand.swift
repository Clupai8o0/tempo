import Foundation

/// Why quick entry could not be read; raw values are the fixture codes.
public enum ShorthandError: String, Error, Sendable, CaseIterable {
    case badInput = "bad_input"
    case needWeight = "need_weight"
    case tooMany = "too_many"
    case repsTooHigh = "reps_too_high"
    case repsTooLow = "reps_too_low"
    case holdTooHigh = "hold_too_high"
    case holdTooLow = "hold_too_low"
    case weightTooHigh = "weight_too_high"
    case rpeOutOfRange = "rpe_out_of_range"
}

/// Quick entry such as `22.5 8-8-7 @9`. For holds, reps are seconds.
public enum Shorthand {
    private static let maxSets = 20

    /// Reads the sets typed. `weighted` is false for moves without load; `maxWeight` is in the unit they are typed in.
    public static func parse(
        _ text: String, weighted: Bool, hold: Bool, maxWeight: Double = 500
    ) -> Result<[SetFact], ShorthandError> {
        do throws(ShorthandError) {
            return .success(try sets(text, weighted: weighted, hold: hold, maxWeight))
        } catch {
            return .failure(error)
        }
    }

    private static func sets(_ text: String, weighted: Bool, hold: Bool, _ maxWeight: Double) throws(ShorthandError) -> [SetFact] {
        let normalized = text.lowercased()
            .replacing("×", with: "x")
            .replacing("*", with: "x")
            // "6 - 5 - 5" reads like "6-5-5".
            .replacing(/[ \t]*([-\/])[ \t]*/) { $0.output.1 }
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var out: [SetFact] = []
        for part in normalized.split(whereSeparator: { $0 == ";" || $0.isNewline }) {
            var group = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if group.isEmpty {
                continue
            }
            var rpe: Double?
            if let suffix = group.firstMatch(of: /(?:@|rpe)[ \t]*([+-]?(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+))$/) {
                guard let value = Double(suffix.output.1.replacing(",", with: ".")), (1.0...10.0).contains(value) else {
                    throw .rpeOutOfRange
                }
                rpe = Rpe.snap(value)
                group = String(group[..<suffix.range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let piece = try parseGroup(group, weighted: weighted, hold: hold, maxWeight)
            if out.count + piece.count > maxSets {
                throw .tooMany
            }
            out += piece.map { SetFact(weightKg: $0.weightKg, reps: $0.reps, rpe: rpe) }
        }
        if out.isEmpty {
            throw .badInput
        }
        return out
    }

    private static func parseGroup(
        _ raw: String, weighted: Bool, hold: Bool, _ maxWeight: Double
    ) throws(ShorthandError) -> [SetFact] {
        var group = raw.replacing(/\s*kg\s*/, with: " ")
            .replacing(/\s+/, with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var bodyweight = false
        if group.hasPrefix("bw") {
            bodyweight = true
            group = String(group.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
            if group.isEmpty {
                throw .badInput
            }
        }
        let compact = group.replacing(/\s*x\s*/, with: "x")

        // weight x reps x sets (70x5x3)
        if let match = compact.wholeMatch(of: /([0-9]+(?:[.,][0-9]+)?)x([0-9]+)x([0-9]+)/) {
            if bodyweight {
                throw .badInput
            }
            let weightKg = try weight(match.output.1)
            let reps = try number(match.output.2)
            return try repeated(try number(match.output.3), weightKg, reps, hold, maxWeight)
        }
        // weight, space, sets x reps (60 3x5)
        if let match = compact.wholeMatch(of: /([0-9]+(?:[.,][0-9]+)?)\s+([0-9]+)x([0-9]+)/) {
            if bodyweight {
                throw .badInput
            }
            let weightKg = try weight(match.output.1)
            let count = try number(match.output.2)
            return try repeated(count, weightKg, try number(match.output.3), hold, maxWeight)
        }
        // With no load, or after "bw", numbers with no "x" are all reps.
        if (!weighted || bodyweight) && !compact.contains("x") {
            return try fromReps(try repList(compact), 0, hold, maxWeight)
        }
        // weight, space, rep list (22.5 8-8-7)
        if let match = group.wholeMatch(of: /([0-9]+(?:[.,][0-9]+)?)\s+([0-9\s,\/\-]+)/) {
            if bodyweight {
                throw .badInput
            }
            let weightKg = try weight(match.output.1)
            let reps = try repList(String(match.output.2))
            try check(weightKg: weightKg, maxWeight)
            return try fromReps(reps, weightKg, hold, maxWeight)
        }
        // sets x reps with no weight
        if bodyweight || !weighted, let match = compact.wholeMatch(of: /([0-9]+)x([0-9]+)/) {
            let count = try number(match.output.1)
            return try repeated(count, 0, try number(match.output.2), hold, maxWeight)
        }
        // one set: weight x reps, or bw x reps
        if let match = compact.wholeMatch(of: /([0-9]+(?:[.,][0-9]+)?)x([0-9]+)/) {
            let weightKg = bodyweight ? 0 : try weight(match.output.1)
            let reps = try number(match.output.2)
            try check(weightKg: weightKg, maxWeight)
            try check(reps: reps, hold)
            return [SetFact(weightKg: weightKg, reps: reps)]
        }
        if bodyweight && compact.hasPrefix("x") {
            let reps = try number(compact.dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)[...])
            try check(reps: reps, hold)
            return [SetFact(weightKg: 0, reps: reps)]
        }
        if !compact.contains("x") {
            let reps = try repList(compact)
            if !bodyweight && weighted {
                throw .needWeight
            }
            return try fromReps(reps, 0, hold, maxWeight)
        }
        throw .badInput
    }

    private static func number(_ text: Substring) throws(ShorthandError) -> Int {
        // 32 bits, as Android reads it: a longer run of digits is unreadable rather than "too high".
        guard let value = Int32(text) else {
            throw .badInput
        }
        return Int(value)
    }

    /// Rounded to the nearest quarter kilo, like a typed weight. A comma is a decimal comma.
    private static func weight(_ text: Substring) throws(ShorthandError) -> Double {
        guard let value = Double(text.replacing(",", with: ".")) else {
            throw .badInput
        }
        return (value * 4 + 0.5).rounded(.down) / 4
    }

    private static func repList(_ part: String) throws(ShorthandError) -> [Int] {
        let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
        // A leading or doubled separator ("-5", "8--7") would hide a negative or missing number.
        guard let first = trimmed.first, let last = trimmed.last, !"-,/".contains(first), !"-,/".contains(last) else {
            throw .badInput
        }
        var reps: [Int] = []
        for chunk in trimmed.split(separator: /[ \t]*[-,\/][ \t]*|\s+/, omittingEmptySubsequences: false) {
            reps.append(try number(chunk))
        }
        return reps
    }

    private static func check(reps: Int, _ hold: Bool) throws(ShorthandError) {
        if reps < 1 {
            throw hold ? .holdTooLow : .repsTooLow
        }
        if reps > (hold ? 300 : 100) {
            throw hold ? .holdTooHigh : .repsTooHigh
        }
    }

    private static func check(weightKg: Double, _ maxWeight: Double) throws(ShorthandError) {
        if weightKg < 0 || weightKg > maxWeight {
            throw .weightTooHigh
        }
    }

    private static func repeated(
        _ count: Int, _ weightKg: Double, _ reps: Int, _ hold: Bool, _ maxWeight: Double
    ) throws(ShorthandError) -> [SetFact] {
        if count < 1 {
            throw .badInput
        }
        if count > maxSets {
            throw .tooMany
        }
        try check(reps: reps, hold)
        try check(weightKg: weightKg, maxWeight)
        return Array(repeating: SetFact(weightKg: weightKg, reps: reps), count: count)
    }

    private static func fromReps(
        _ reps: [Int], _ weightKg: Double, _ hold: Bool, _ maxWeight: Double
    ) throws(ShorthandError) -> [SetFact] {
        if reps.isEmpty {
            throw .badInput
        }
        if reps.count > maxSets {
            throw .tooMany
        }
        for value in reps {
            try check(weightKg: weightKg, maxWeight)
            try check(reps: value, hold)
        }
        return reps.map { SetFact(weightKg: weightKg, reps: $0) }
    }
}
