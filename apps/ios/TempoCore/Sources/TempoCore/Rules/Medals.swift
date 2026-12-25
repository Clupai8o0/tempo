/// One medal ladder.
public enum MedalTrack: String, CaseIterable, Sendable, Codable {
    case squat, bench, deadlift, press, total, bests, checkIns = "check-ins"

    /// Catalogue slugs whose weight counts for this track; empty for the last three.
    public var exercises: Set<String> {
        switch self {
        case .squat:
            [
                "barbell-squat", "barbell-full-squat", "olympic-squat", "narrow-stance-squats",
                "wide-stance-barbell-squat", "front-barbell-squat", "front-squat-clean-grip",
            ]
        case .bench:
            [
                "barbell-bench-press-medium-grip", "bench-press-powerlifting",
                "close-grip-barbell-bench-press", "wide-grip-barbell-bench-press",
            ]
        case .deadlift:
            ["barbell-deadlift", "sumo-deadlift", "deficit-deadlift"]
        case .press:
            ["standing-military-press", "barbell-shoulder-press", "seated-barbell-military-press"]
        case .total, .bests, .checkIns:
            []
        }
    }

    /// Whether the steps are weights in the person's unit, rather than a count.
    public var isWeight: Bool {
        switch self {
        case .squat, .bench, .deadlift, .press, .total: true
        case .bests, .checkIns: false
        }
    }

    /// The steps of this ladder in the person's unit.
    public func steps(_ unit: WeightUnit) -> [Double] {
        switch (self, unit) {
        case (.squat, .kg): [40, 60, 80, 100, 120, 140, 180, 220]
        case (.squat, .lb): [95, 135, 185, 225, 275, 315, 405, 495]
        case (.bench, .kg): [30, 40, 60, 80, 100, 120, 140, 180]
        case (.bench, .lb): [65, 95, 135, 185, 225, 275, 315, 405]
        case (.deadlift, .kg): [60, 80, 100, 140, 180, 220, 260]
        case (.deadlift, .lb): [135, 185, 225, 315, 405, 495, 585]
        case (.press, .kg): [20, 30, 40, 50, 60, 80, 100]
        case (.press, .lb): [45, 65, 95, 115, 135, 185, 225]
        case (.total, .kg): [10_000, 25_000, 50_000, 100_000, 250_000, 500_000, 1_000_000]
        case (.total, .lb): [25_000, 50_000, 100_000, 250_000, 500_000, 1_000_000, 2_000_000]
        case (.bests, _): [5, 10, 25, 50, 100, 250]
        case (.checkIns, _): [4, 12, 26, 52, 104]
        }
    }
}

/// The heaviest set of one move in one session.
public struct MedalLift: Sendable, Hashable {
    public var day: LocalDay
    public var exercise: String
    public var kg: Double

    public init(day: LocalDay, exercise: String, kg: Double) {
        self.day = day
        self.exercise = exercise
        self.kg = kg
    }
}

/// A finished session as the medals see it.
public struct MedalSession: Sendable, Hashable {
    public var day: LocalDay
    public var volumeKg: Double
    public var records: Int

    public init(day: LocalDay, volumeKg: Double, records: Int) {
        self.day = day
        self.volumeKg = volumeKg
        self.records = records
    }
}

/// Progress along one medal ladder.
public struct MedalProgress: Sendable, Hashable, Identifiable {
    public var track: MedalTrack
    /// In the person's unit for weights, else a count.
    public var value: Double
    public var steps: [Double]
    /// The day each earned step was first reached, in step order. Always as long as the number of steps earned.
    public var days: [LocalDay]

    public var id: MedalTrack { track }

    /// The highest earned step, nil when none.
    public var latest: Double? {
        let earned = min(days.count, steps.count)
        return earned > 0 ? steps[earned - 1] : nil
    }

    /// The first step not earned yet, nil when all are.
    public var next: Double? {
        days.count < steps.count ? steps[days.count] : nil
    }

    /// 0...1 of the way from `latest ?? 0` to `next`; 1 when all are earned.
    public var share: Double {
        guard let next else {
            return 1
        }
        let floor = latest ?? 0
        let span = next - floor
        guard span > 0 else {
            return 1
        }
        return min(1, max(0, (value - floor) / span))
    }

    public init(track: MedalTrack, value: Double, steps: [Double], days: [LocalDay]) {
        self.track = track
        self.value = value
        self.steps = steps
        self.days = days
    }
}

/// Progress across all medal tracks.
public enum Medals {
    private static let kgPerLb = 0.45359237
    private static let totalAllowance = 0.001

    /// Whether the check-ins habit medal should be shown for this person.
    public static func countsCheckIns(
        body: BodyProfile?, latestKg: Double?, clinicianTarget: Bool, today: LocalDay
    ) -> Bool {
        if clinicianTarget {
            return false
        }
        guard let body else {
            return true
        }
        if body.noAutoTarget || body.goal == .track || Targets.age(birthYear: body.birthYear, today: today) < 19 {
            return false
        }
        let metres = body.heightCm / 100
        let weight = latestKg ?? body.weightKg
        return metres > 0 && weight / (metres * metres) >= 18.5
    }

    /// `lifts`, `sessions` and `weighInDays` come oldest first.
    public static func progress(
        lifts: [MedalLift], sessions: [MedalSession], weighInDays: [LocalDay], unit: WeightUnit, countsCheckIns: Bool
    ) -> [MedalProgress] {
        MedalTrack.allCases.compactMap { track in
            switch track {
            case .squat, .bench, .deadlift, .press:
                liftProgress(track, lifts: lifts, unit: unit)
            case .total:
                totalProgress(sessions: sessions, unit: unit)
            case .bests:
                bestsProgress(sessions: sessions, unit: unit)
            case .checkIns:
                countsCheckIns ? checkInsProgress(weighInDays: weighInDays, unit: unit) : nil
            }
        }
    }

    private static func liftProgress(_ track: MedalTrack, lifts: [MedalLift], unit: WeightUnit) -> MedalProgress {
        let slugs = track.exercises
        let steps = track.steps(unit)
        var bestKg = 0.0
        var days: [LocalDay] = []
        for lift in lifts where slugs.contains(lift.exercise) {
            if lift.kg > bestKg {
                bestKg = lift.kg
            }
            let shown = unit.fromKg(lift.kg)
            while days.count < steps.count && shown >= steps[days.count] {
                days.append(lift.day)
            }
        }
        return MedalProgress(track: track, value: bestKg > 0 ? unit.fromKg(bestKg) : 0, steps: steps, days: days)
    }

    private static func totalProgress(sessions: [MedalSession], unit: WeightUnit) -> MedalProgress {
        let steps = MedalTrack.total.steps(unit)
        var totalKg = 0.0
        var days: [LocalDay] = []
        for session in sessions {
            totalKg += session.volumeKg
            let shown = unit == .kg ? totalKg : totalKg / kgPerLb
            while days.count < steps.count && shown + totalAllowance >= steps[days.count] {
                days.append(session.day)
            }
        }
        let value = unit == .kg ? totalKg : totalKg / kgPerLb
        return MedalProgress(track: .total, value: value, steps: steps, days: days)
    }

    private static func bestsProgress(sessions: [MedalSession], unit: WeightUnit) -> MedalProgress {
        let steps = MedalTrack.bests.steps(unit)
        var total = 0
        var days: [LocalDay] = []
        for session in sessions {
            total += session.records
            while days.count < steps.count && Double(total) >= steps[days.count] {
                days.append(session.day)
            }
        }
        return MedalProgress(track: .bests, value: Double(total), steps: steps, days: days)
    }

    private static func checkInsProgress(weighInDays: [LocalDay], unit: WeightUnit) -> MedalProgress {
        let steps = MedalTrack.checkIns.steps(unit)
        var weeks: Set<LocalDay> = []
        var days: [LocalDay] = []
        for day in weighInDays {
            if weeks.insert(day.weekStart).inserted {
                while days.count < steps.count && Double(weeks.count) >= steps[days.count] {
                    days.append(day)
                }
            }
        }
        return MedalProgress(track: .checkIns, value: Double(weeks.count), steps: steps, days: days)
    }
}
