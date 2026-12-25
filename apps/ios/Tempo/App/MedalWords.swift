import TempoCore

/// Names and plain rules of the medal tracks.
extension MedalTrack {
    var title: String {
        switch self {
        case .squat:
            return "Squat"
        case .bench:
            return "Bench press"
        case .deadlift:
            return "Deadlift"
        case .press:
            return "Overhead press"
        case .total:
            return "Total lifted"
        case .bests:
            return "New bests"
        case .checkIns:
            return "Weigh-in weeks"
        }
    }

    var how: String {
        switch self {
        case .squat:
            return "Your heaviest set on any barbell squat."
        case .bench:
            return "Your heaviest set on any flat barbell bench press."
        case .deadlift:
            return "Your heaviest set on any barbell deadlift."
        case .press:
            return "Your heaviest set on any barbell overhead press."
        case .total:
            return "Everything you ever lifted, added up."
        case .bests:
            return "Every time you beat a personal best."
        case .checkIns:
            return "Weeks with a weigh-in. Once a week is enough, and the number never matters."
        }
    }

    /// A step inside the medal itself: "100", "25k", "1M".
    func mark(_ step: Double) -> String {
        step >= 1_000_000 ? "\(Copy.number(step / 1_000_000))M" : Copy.compact(step)
    }

    /// "100 kg", "25,000 kg", "10 bests", "12 weeks"
    func amount(_ value: Double, _ unit: WeightUnit) -> String {
        switch self {
        case .squat, .bench, .deadlift, .press:
            return "\(Copy.number(value)) \(unit.rawValue)"
        case .total:
            return "\(Copy.grouped(Int(value.rounded()))) \(unit.rawValue)"
        case .bests:
            return Copy.count(Int(value), "best")
        case .checkIns:
            return Copy.count(Int(value), "week")
        }
    }

    /// A step as a medal's name: "Squat 100 kg", "25,000 kg lifted", "10 new bests".
    func medal(_ step: Double, _ unit: WeightUnit) -> String {
        switch self {
        case .squat, .bench, .deadlift, .press:
            return "\(title) \(amount(step, unit))"
        case .total:
            return "\(amount(step, unit)) lifted"
        case .bests:
            return "\(Copy.grouped(Int(step))) new bests"
        case .checkIns:
            return "\(Copy.grouped(Int(step))) weigh-in weeks"
        }
    }
}

extension MedalProgress {
    /// "7.5 kg to go for 100 kg", "The first is at 40 kg", or that there is nothing left.
    func ahead(_ unit: WeightUnit) -> String {
        guard let next else {
            return "Every medal earned"
        }
        guard value > 0 else {
            return "The first is at \(track.amount(next, unit))"
        }
        return "\(gap(unit)) to go for \(track.amount(next, unit))"
    }

    /// "7.5 kg": what is left to the next medal.
    func gap(_ unit: WeightUnit) -> String {
        let left = (next ?? value) - value
        // A total a few grams short must not read "0 kg to go".
        return track.amount(track == .total ? max(1, left.rounded(.up)) : left, unit)
    }

    /// The lifting medal within easiest reach; the running total while nothing has been lifted yet.
    /// Weigh-ins are never the one put forward: they earn a medal quietly, and are not something to chase.
    static func nearest(_ all: [MedalProgress]) -> MedalProgress? {
        let open = all.filter { $0.next != nil && $0.track != .checkIns }
        guard let best = open.max(by: { $0.share < $1.share }), best.share > 0 else {
            return open.first { $0.track == .total } ?? open.first
        }
        return best
    }
}

/// A medal step earned in the session that just ended.
struct MedalGain: Hashable {
    let track: MedalTrack
    let step: Double
    let next: Double?

    /// The highest new step of each track that has more of them than before.
    /// Never weigh-ins: a workout does not earn those, and the ladder can appear on a birthday mid-session.
    static func between(_ before: [MedalProgress], _ after: [MedalProgress]) -> [MedalGain] {
        let had = Dictionary(before.map { ($0.track, $0.days.count) }) { a, _ in a }
        return after.compactMap { medal in
            guard medal.track != .checkIns, medal.days.count > had[medal.track] ?? 0, let step = medal.latest else {
                return nil
            }
            return MedalGain(track: medal.track, step: step, next: medal.next)
        }
    }
}
