/// Weight step and rest when the person has not chosen their own.
public enum Defaults {
    /// A positive finite override wins, else the step goes by equipment.
    public static func weightStepKg(_ move: MoveTraits, override: Double?) -> Double {
        if let override, override.isFinite, override > 0 {
            return override
        }
        return switch move.equipment {
        case "Dumbbell": 2
        case "Kettlebell": 4
        case "Machine": 5
        default: 2.5
        }
    }

    /// An override is held between 30 and 300 seconds.
    public static func restSeconds(_ move: MoveTraits, override: Int?) -> Int {
        if let override {
            return min(max(override, 30), 300)
        }
        if move.hold {
            return 45
        }
        return switch move.equipment {
        case "Bodyweight", "Kettlebell": 60
        case "Barbell": move.reps <= 6 ? 150 : 120
        default: 90
        }
    }
}
