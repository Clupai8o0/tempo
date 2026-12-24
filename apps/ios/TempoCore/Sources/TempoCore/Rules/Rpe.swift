/// Effort ratings.
public enum Rpe {
    /// The nearest half step from 1 to 10. A value that is not finite gives NaN, so check before storing it.
    public static func snap(_ value: Double) -> Double {
        guard value.isFinite else {
            return .nan
        }
        return (min(max(value, 1), 10) * 2 + 0.5).rounded(.down) / 2
    }
}
