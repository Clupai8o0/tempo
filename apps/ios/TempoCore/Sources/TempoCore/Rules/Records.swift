/// The five kinds of new best, in the order a set can report them.
public enum RecordKind: String, Codable, Sendable {
    case weight = "WEIGHT", e1rm = "E1RM", repsAtWeight = "REPS_AT_WEIGHT", reps = "REPS", hold = "HOLD"
}

/// The most reps done at one weight.
public struct WeightReps: Codable, Sendable, Hashable {
    public var weightKg: Double
    public var reps: Int

    enum CodingKeys: String, CodingKey {
        case weightKg = "weight_kg", reps
    }

    public init(weightKg: Double, reps: Int) {
        self.weightKg = weightKg
        self.reps = reps
    }
}

/// Everything about one move's earlier sets that judging a new set needs. For holds, reps are seconds.
public struct LiftRecord: Codable, Sendable, Hashable {
    public var count, mostReps, mostRepsNoLoad, longestHoldSeconds: Int
    public var heaviestKg: Double
    public var bestE1rm: Double?
    /// Sorted by weight, lightest first.
    public var repsAtWeight: [WeightReps]

    enum CodingKeys: String, CodingKey {
        case count, mostReps = "most_reps", mostRepsNoLoad = "most_reps_no_load"
        case longestHoldSeconds = "longest_hold_seconds", heaviestKg = "heaviest_kg"
        case bestE1rm = "best_e1rm", repsAtWeight = "reps_at_weight"
    }

    /// A record with no sets yet.
    public init() {
        count = 0
        mostReps = 0
        mostRepsNoLoad = 0
        longestHoldSeconds = 0
        heaviestKg = 0
        bestE1rm = nil
        repsAtWeight = []
    }

    /// The record after these sets.
    public init(sets: some Sequence<SetFact>) {
        self.init()
        for set in sets {
            add(set)
        }
    }

    /// Folds one more set in.
    public mutating func add(_ set: SetFact) {
        count += 1
        heaviestKg = max(heaviestKg, set.weightKg)
        if let estimate = Records.e1rm(weightKg: set.weightKg, reps: set.reps) {
            bestE1rm = max(bestE1rm ?? estimate, estimate)
        }
        mostReps = max(mostReps, set.reps)
        longestHoldSeconds = max(longestHoldSeconds, set.reps)
        if set.weightKg == 0 {
            mostRepsNoLoad = max(mostRepsNoLoad, set.reps)
        }
        let index = firstIndex(atLeast: set.weightKg)
        if index < repsAtWeight.count && repsAtWeight[index].weightKg == set.weightKg {
            repsAtWeight[index].reps = max(repsAtWeight[index].reps, set.reps)
        } else {
            repsAtWeight.insert(WeightReps(weightKg: set.weightKg, reps: set.reps), at: index)
        }
    }

    /// Position of the first entry at this weight or heavier.
    func firstIndex(atLeast weightKg: Double) -> Int {
        var low = 0
        var high = repsAtWeight.count
        while low < high {
            let middle = (low + high) / 2
            if repsAtWeight[middle].weightKg < weightKg {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}

/// Decides what counts as a new best.
public enum Records {
    /// Estimated one-rep max; nil above 12 reps or for unusable input.
    public static func e1rm(weightKg: Double, reps: Int) -> Double? {
        guard weightKg.isFinite, weightKg >= 0, (1...12).contains(reps) else {
            return nil
        }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }

    /// The bests a set beats, judged against the earlier sets of the same move.
    public static func judge(_ set: SetFact, move: MoveTraits, against record: LiftRecord) -> [RecordKind] {
        if record.count == 0 {
            return []
        }
        if move.hold {
            return set.reps > record.longestHoldSeconds ? [.hold] : []
        }
        if move.assisted {
            // Only sets with this much help or less count, so extra help never wins on its own.
            // A level below anything tried before is a baseline.
            var previous: Int?
            for entry in record.repsAtWeight {
                if entry.weightKg > set.weightKg {
                    break
                }
                previous = max(previous ?? entry.reps, entry.reps)
            }
            guard let previous else {
                return []
            }
            return set.reps > previous ? [.reps] : []
        }
        // Weights are sorted, so a 0 kg entry can only be first.
        if move.baseKg > 0 && set.weightKg == 0 && record.repsAtWeight.first?.weightKg != 0 {
            // A warm-up or a slip: a baseline, not a best.
            return []
        }
        if move.baseKg <= 0 || set.weightKg == 0 {
            let previous = move.baseKg <= 0 ? record.mostReps : record.mostRepsNoLoad
            return set.reps > previous ? [.reps] : []
        }
        if set.weightKg > record.heaviestKg {
            return [.weight]
        }
        var kinds: [RecordKind] = []
        if let estimate = e1rm(weightKg: set.weightKg, reps: set.reps), let best = record.bestE1rm, estimate > best + 0.01 {
            kinds.append(.e1rm)
        }
        var previous = 0
        for entry in record.repsAtWeight[record.firstIndex(atLeast: set.weightKg)...] {
            previous = max(previous, entry.reps)
        }
        if set.reps > previous {
            kinds.append(.repsAtWeight)
        }
        return kinds
    }
}
