/// Weight moved.
public enum Volume {
    /// Weight times reps; assisted moves and holds add nothing.
    public static func kg(_ set: SetFact, move: MoveTraits) -> Double {
        move.assisted || move.hold ? 0 : set.weightKg * Double(set.reps)
    }
}
