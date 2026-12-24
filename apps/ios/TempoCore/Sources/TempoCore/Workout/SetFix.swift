import Foundation

extension SetFact {
    /// Whether this set is a lesser one: lighter, or as heavy for fewer reps. On an assisted move less help is better.
    public func isBelow(_ other: SetFact, assisted: Bool) -> Bool {
        if weightKg != other.weightKg {
            return assisted ? weightKg > other.weightKg : weightKg < other.weightKg
        }
        return reps < other.reps
    }
}

/// What correcting or deleting one past set does to a move's best set, so the app can say so before saving.
public enum SetFix: Sendable, Hashable {
    /// The best set stays what it was.
    case none
    /// The corrected set is the best now.
    case becomesBest(SetFact)
    /// It was the best; another set takes over.
    case fallsBack(to: SetFact)
    /// It was the only set that counted.
    case clearsBest

    /// `new` is nil for a delete. Quiet sessions never set a best.
    public static func effect(of id: String, to new: SetFact?, in sessions: [LiftSession], assisted: Bool) -> SetFix {
        let counted = sessions.filter { !$0.quiet }.flatMap(\.sets)
        guard let old = counted.first(where: { $0.id == id })?.fact else {
            return .none
        }
        let best = counted.filter { $0.id != id }.map(\.fact).max { $0.isBelow($1, assisted: assisted) }
        let wasBest = best?.isBelow(old, assisted: assisted) ?? true
        guard let new else {
            return wasBest ? best.map { .fallsBack(to: $0) } ?? .clearsBest : .none
        }
        guard new.weightKg != old.weightKg || new.reps != old.reps else {
            return .none
        }
        if best?.isBelow(new, assisted: assisted) ?? true {
            return .becomesBest(new)
        }
        return wasBest ? best.map { .fallsBack(to: $0) } ?? .none : .none
    }
}
