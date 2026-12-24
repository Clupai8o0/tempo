/// What a plan asks of one move; empty reps or weight mean "as last time".
public struct PlannedSets: Sendable, Hashable, Codable {
    public var sets: Int
    public var reps: Int?
    public var weightKg: Double?

    enum CodingKeys: String, CodingKey {
        case sets, reps, weightKg = "weight_kg"
    }

    public init(sets: Int, reps: Int? = nil, weightKg: Double? = nil) {
        self.sets = sets
        self.reps = reps
        self.weightKg = weightKg
    }
}

/// The numbers a new workout starts with.
public enum Prefill {
    /// One unrated set per planned set. `lastSets` is the latest non-quiet session of the move.
    public static func sets(
        move: MoveTraits, item: PlannedSets, lastSets: [SetFact], bestKg: Double?, nextBumpKg: Double?, quietDay: Bool
    ) -> [SetFact] {
        (0..<max(0, item.sets)).map { index in
            let previous = index < lastSets.count ? lastSets[index] : lastSets.last
            let best = bestKg.flatMap { $0 > 0 ? $0 : nil }
            var weight = 0.0
            if move.baseKg > 0 {
                weight = (item.weightKg ?? previous?.weightKg ?? best ?? move.baseKg) + (nextBumpKg ?? 0)
                if quietDay {
                    // An easier set; for assisted moves that means more help.
                    let eased = move.assisted ? weight / 0.9 : weight * 0.9
                    let rounded = (eased / 2.5 + 0.5).rounded(.down) * 2.5
                    // Rounding must not make a light weight heavier, or take it to nothing.
                    if rounded > 0, move.assisted ? rounded > weight : rounded < weight {
                        weight = rounded
                    }
                }
            }
            return SetFact(weightKg: weight, reps: item.reps ?? previous?.reps ?? move.reps)
        }
    }
}
