/// The ticked sets of one block of the finished session.
public struct BumpBlock: Sendable {
    public var exercise: String
    public var sets: [SetFact]

    public init(exercise: String, sets: [SetFact]) {
        self.exercise = exercise
        self.sets = sets
    }
}

/// Weight to add next time.
public enum Bumps {
    /// Keyed by exercise. Heaviest sets all rated 7 or lower earn one step; "Easy" gives the heaviest move 2.5 kg.
    public static func next(
        feel: String, moves: [String: MoveTraits], weightSteps: [String: Double], blocks: [BumpBlock]
    ) -> [String: Double] {
        var bumps: [String: Double] = [:]
        var order: [String] = []
        var sets: [String: [SetFact]] = [:]
        for block in blocks where moves[block.exercise]?.isLoaded == true {
            if sets[block.exercise] == nil {
                order.append(block.exercise)
            }
            sets[block.exercise, default: []] += block.sets
        }
        var heaviest: (exercise: String, weightKg: Double)?
        for exercise in order {
            guard let move = moves[exercise], let done = sets[exercise], let weight = done.map(\.weightKg).max() else {
                continue
            }
            let top = done.filter { $0.weightKg == weight && weight > 0 }
            if !top.isEmpty && top.allSatisfy({ $0.rpe.map { $0 <= 7 } == true }) {
                bumps[exercise] = Defaults.weightStepKg(move, override: weightSteps[exercise])
            }
        }
        // Block order breaks ties for the heaviest set.
        for block in blocks where moves[block.exercise]?.isLoaded == true {
            for set in block.sets where heaviest.map({ set.weightKg > $0.weightKg }) ?? true {
                heaviest = (block.exercise, set.weightKg)
            }
        }
        if feel == "Easy", let heaviest {
            bumps[heaviest.exercise] = 2.5
        }
        return bumps
    }
}
