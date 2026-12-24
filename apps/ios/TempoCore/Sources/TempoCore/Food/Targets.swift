import Foundation

/// Which burn equation and floor apply.
public enum Sex: String, Codable, Sendable, CaseIterable { case female, male, average }
/// What the person wants their weight to do; `track` means no target at all.
public enum FoodGoal: String, Codable, Sendable, CaseIterable { case lose, keep, gain, track }
/// How fast: gentle, steady and faster lose weight; lean and faster gain it.
public enum FoodPace: String, Codable, Sendable, CaseIterable { case gentle, steady, faster, lean }

/// The body answers, one per person.
public struct BodyProfile: Codable, Sendable, Hashable {
    public var sex: Sex
    public var birthYear: Int
    public var heightCm: Double
    public var weightKg: Double
    /// 1 mostly sitting to 4 hard physical work.
    public var activity: Int
    public var goal: FoodGoal
    public var pace: FoodPace?
    /// Any screening answer but "none": no number is ever suggested.
    public var noAutoTarget: Bool

    enum CodingKeys: String, CodingKey {
        case sex, birthYear = "birth_year", heightCm = "height_cm", weightKg = "weight_kg"
        case activity, goal, pace, noAutoTarget = "no_auto_target"
    }

    public init(
        sex: Sex, birthYear: Int, heightCm: Double, weightKg: Double, activity: Int,
        goal: FoodGoal = .keep, pace: FoodPace? = nil, noAutoTarget: Bool = false
    ) {
        self.sex = sex
        self.birthYear = birthYear
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.activity = activity
        self.goal = goal
        self.pace = pace
        self.noAutoTarget = noAutoTarget
    }
}

/// Why the target maths refused its input.
public enum TargetError: Error, Sendable, Hashable {
    case ageOutOfRange, birthYearOutOfRange, heightOutOfRange, weightOutOfRange, activityOutOfRange
    case underNineteen, lossPaceNotAllowed, unknownGainPace
}

/// Why a goal and pace cannot be saved together.
public enum PaceError: Error, Sendable, Hashable {
    case paceDoesNotMatchGoal, noLossForBody, lossPaceNotSuggested
}

/// Why there is no suggested number.
public enum NoTargetReason: Sendable, Hashable { case noAutoTarget, underNineteen, justTrack }

/// A suggested daily calorie number and how it was reached.
public struct TargetSuggestion: Sendable, Hashable {
    public var burnKcal: Double
    public var targetKcal: Int
    public var targetKj: Int
    /// Expected loss a week; nil unless losing.
    public var paceKgPerWeek: Double?
    /// The target was raised to the floor, so the pace is slower than asked.
    public var floorApplied: Bool
    /// The deficit was capped at about 1% of body weight a week.
    public var capApplied: Bool
}

/// A number, or the reason there is none.
public enum Recommendation: Sendable, Hashable {
    case target(TargetSuggestion)
    case none(NoTargetReason)
}

/// The paces this body may pick.
public struct AllowedPaces: Sendable, Hashable {
    public var lose: [FoodPace]
    public var gain: [FoodPace]
    public var canLose: Bool
}

/// One goal and pace the person may pick, with its number.
public struct TargetOption: Sendable, Hashable {
    public var goal: FoodGoal
    public var pace: FoodPace?
    public var targetKcal: Int
    public var targetKj: Int
    public var kgPerWeek: Double?
    public var floorApplied: Bool
    public var capApplied: Bool
}

/// Every allowed choice for a body, or the reason none is offered.
public struct TargetOptions: Sendable, Hashable {
    /// Set means no number at all, and `options` is empty.
    public var none: NoTargetReason?
    public var burnKcal: Int?
    public var options: [TargetOption]
    public var defaultLosePace: FoodPace?

    /// The option matching a saved goal and pace.
    public func suggestion(goal: FoodGoal, pace: FoodPace?) -> TargetOption? {
        let wanted = goal == .lose ? pace ?? defaultLosePace : pace
        return options.first { $0.goal == goal && $0.pace == wanted }
    }
}

/// Why a typed calorie target cannot be saved.
public enum ManualTargetProblem: Sendable, Hashable { case outOfRange, belowFloor, underNineteen }

/// One stored calorie target.
public struct TargetRow: Codable, Sendable, Hashable {
    public var effectiveFrom: LocalDay
    public var kcal: Int
    public var setByClinician: Bool

    enum CodingKeys: String, CodingKey {
        case effectiveFrom = "effective_from", kcal, setByClinician = "set_by_clinician"
    }

    public init(effectiveFrom: LocalDay, kcal: Int, setByClinician: Bool = false) {
        self.effectiveFrom = effectiveFrom
        self.kcal = kcal
        self.setByClinician = setByClinician
    }
}

/// Calorie targets and their safeguards (2023 National Academies equations).
public enum Targets {
    /// The range a typed target may take, with or without a clinician.
    public static let manualRange = 800...6000

    /// The lowest target suggested, or typed without a clinician.
    public static func floorKcal(_ sex: Sex) -> Int {
        switch sex {
        case .female: 1200
        case .male: 1500
        case .average: 1350
        }
    }

    /// The youngest the person can be: a birth year leaves the age uncertain by one.
    /// Pass the calendar day, not the food day.
    public static func age(birthYear: Int, today: LocalDay) -> Int {
        today.ymd.year - birthYear - 1
    }

    /// Daily burn in kcal. `age` is year minus birth year.
    public static func estimateBurn(_ p: BodyProfile, age: Int) throws -> Double {
        try validate(p, age: age)
        guard age >= 19 else {
            throw TargetError.underNineteen
        }
        return burn(p, age: age)
    }

    /// The loss and gain paces this body may pick. `age` is year minus birth year.
    public static func allowedPaces(_ p: BodyProfile, age: Int) throws -> AllowedPaces {
        try validate(p, age: age)
        let metres = p.heightCm / 100
        let bmi = p.weightKg / (metres * metres)
        // No loss for teens, underweight, older adults below obesity, or a body that
        // already burns no more than the floor.
        let canLose = age >= 19 && bmi >= 18.5 && (age < 65 || bmi >= 30)
            && burn(p, age: age) > Double(floorKcal(p.sex))
        let lose: [FoodPace] = !canLose ? [] : age >= 65 ? [.gentle]
            : p.activity == 4 ? [.gentle, .steady] : [.gentle, .steady, .faster]
        return AllowedPaces(lose: lose, gain: [.lean, .faster], canLose: canLose)
    }

    /// The number for one goal and pace. `age` is year minus birth year; this alone does not
    /// allow for the uncertain birthday, so screens use `options`, which does.
    public static func recommend(_ p: BodyProfile, age: Int) throws -> Recommendation {
        guard (0...120).contains(age) else {
            throw TargetError.ageOutOfRange
        }
        // Under 19 outranks screening and just-track: a teen sees the teen message.
        if age < 19 {
            return .none(.underNineteen)
        }
        if p.noAutoTarget {
            return .none(.noAutoTarget)
        }
        if p.goal == .track {
            return .none(.justTrack)
        }
        try validate(p, age: age)
        let burnKcal = burn(p, age: age)
        var result = TargetSuggestion(
            burnKcal: burnKcal, targetKcal: 0, targetKj: 0, paceKgPerWeek: nil, floorApplied: false, capApplied: false
        )
        switch p.goal {
        case .lose:
            let pace = p.pace ?? (age >= 65 ? .gentle : .steady)
            let allowed = try allowedPaces(p, age: age)
            guard allowed.canLose, allowed.lose.contains(pace) else {
                throw TargetError.lossPaceNotAllowed
            }
            let requested: Double = (pace == .gentle ? 0.25 : pace == .steady ? 0.5 : 0.75) * 1100
            let cap = 11 * p.weightKg
            let deficit = min(requested, cap)
            let floor = Double(floorKcal(p.sex))
            result.capApplied = cap < requested
            let rounded = ((burnKcal - deficit) / 50).rounded(.up) * 50
            // A loss target never goes above what keeps weight steady.
            let target = min(max(rounded, floor), (burnKcal / 50).rounded(.down) * 50)
            result.targetKcal = Int(target)
            // Includes a floor reached by rounding up from below it.
            result.floorApplied = burnKcal - deficit < floor
            result.paceKgPerWeek = max(0, roundHalfUp((burnKcal - target) * 7 / 7700 * 100) / 100)
        case .gain:
            let pace = p.pace ?? .lean
            guard pace == .lean || pace == .faster else {
                throw TargetError.unknownGainPace
            }
            result.targetKcal = Int(roundHalfUp((burnKcal + (pace == .lean ? 250 : 500)) / 50) * 50)
        case .keep, .track:
            result.targetKcal = Int(roundHalfUp(burnKcal / 50) * 50)
        }
        result.targetKj = Int(roundHalfUp(Double(result.targetKcal) * 4.184 / 100) * 100)
        return .target(result)
    }

    /// Every goal's number for a body; its `goal` and `pace` are ignored. A live clinician
    /// target suppresses suggestions, as a screening "yes" does.
    public static func options(_ p: BodyProfile, today: LocalDay, clinicianTarget: Bool) throws -> TargetOptions {
        guard (1900...2100).contains(p.birthYear) else {
            throw TargetError.birthYearOutOfRange
        }
        try validateBody(p)
        let age = today.ymd.year - p.birthYear
        guard (0...120).contains(age) else {
            throw TargetError.birthYearOutOfRange
        }
        let youngest = Targets.age(birthYear: p.birthYear, today: today)
        if youngest < 19 {
            return TargetOptions(none: .underNineteen, burnKcal: nil, options: [], defaultLosePace: nil)
        }
        if p.noAutoTarget || clinicianTarget {
            return TargetOptions(none: .noAutoTarget, burnKcal: nil, options: [], defaultLosePace: nil)
        }
        let paces = try allowedPaces(p, age: age)
        var choices: [(FoodGoal, FoodPace?)] = [(.keep, nil)]
        choices += paces.lose.map { (.lose, $0) }
        choices += paces.gain.map { (.gain, $0) }
        var options: [TargetOption] = []
        for (goal, pace) in choices {
            var about = p
            about.goal = goal
            about.pace = pace
            if case .target(let t) = try recommend(about, age: age) {
                options.append(TargetOption(
                    goal: goal, pace: pace, targetKcal: t.targetKcal, targetKj: t.targetKj,
                    kgPerWeek: t.paceKgPerWeek, floorApplied: t.floorApplied, capApplied: t.capApplied
                ))
            }
        }
        return TargetOptions(
            none: nil, burnKcal: Int(roundHalfUp(burn(p, age: age))), options: options,
            defaultLosePace: paces.lose.isEmpty ? nil : age >= 65 ? .gentle : .steady
        )
    }

    /// The pace to store with a goal, or why that pair cannot be saved.
    public static func resolvePace(goal: FoodGoal, pace: FoodPace?, options: TargetOptions) throws -> FoodPace? {
        if (goal == .lose && pace == .lean)
            || (goal == .gain && pace != nil && pace != .lean && pace != .faster)
            || ((goal == .keep || goal == .track) && pace != nil) {
            throw PaceError.paceDoesNotMatchGoal
        }
        // With no numbers at all a loss pace means nothing, so none is stored.
        let resolved: FoodPace? = goal == .lose ? (options.none == nil ? pace ?? options.defaultLosePace : nil)
            : goal == .gain ? pace ?? .lean : nil
        if goal == .lose && options.none == nil {
            let lose = options.options.filter { $0.goal == .lose }
            if lose.isEmpty {
                throw PaceError.noLossForBody
            }
            if !lose.contains(where: { $0.pace == resolved }) {
                throw PaceError.lossPaceNotSuggested
            }
        }
        return resolved
    }

    /// Checks a typed target. `age` is the youngest possible age (`age(birthYear:today:)`),
    /// nil without a profile; a nil `sex` uses the average floor.
    public static func checkManual(kcal: Int, sex: Sex?, age: Int?, setByClinician: Bool) -> ManualTargetProblem? {
        if !manualRange.contains(kcal) {
            return .outOfRange
        }
        if setByClinician {
            return nil
        }
        if kcal < floorKcal(sex ?? .average) {
            return .belowFloor
        }
        if let age, age < 19 {
            return .underNineteen
        }
        return nil
    }

    /// The target in force on a day: the newest start on or before it; among equals the
    /// later element wins, so pass rows oldest-written first.
    public static func live(_ rows: [TargetRow], on day: LocalDay) -> TargetRow? {
        var best: TargetRow?
        for row in rows where row.effectiveFrom <= day {
            if best.map({ row.effectiveFrom >= $0.effectiveFrom }) ?? true {
                best = row
            }
        }
        return best
    }

    /// The row to write when a suggestion is accepted, or nil while a clinician's number is live.
    /// No floor check: a small body's keep number may sit below the manual floor.
    public static func applySuggestion(_ kcal: Int, to rows: [TargetRow], today: LocalDay) -> TargetRow? {
        if live(rows, on: today)?.setByClinician == true {
            return nil
        }
        return TargetRow(effectiveFrom: today, kcal: kcal)
    }

    private static func validate(_ p: BodyProfile, age: Int) throws {
        guard (0...120).contains(age) else {
            throw TargetError.ageOutOfRange
        }
        try validateBody(p)
    }

    private static func validateBody(_ p: BodyProfile) throws {
        guard p.heightCm >= 100, p.heightCm <= 250 else {
            throw TargetError.heightOutOfRange
        }
        guard p.weightKg >= 25, p.weightKg <= 350 else {
            throw TargetError.weightOutOfRange
        }
        guard (1...4).contains(p.activity) else {
            throw TargetError.activityOutOfRange
        }
    }

    private static func burn(_ p: BodyProfile, age: Int) -> Double {
        func calculate(_ table: [[Double]]) -> Double {
            let c = table[p.activity - 1]
            return c[0] + c[1] * Double(age) + c[2] * p.heightCm + c[3] * p.weightKg
        }
        switch p.sex {
        case .male: return calculate(male)
        case .female: return calculate(female)
        case .average: return (calculate(male) + calculate(female)) / 2
        }
    }

    // Constant, age, height, weight; one row per activity level.
    private static let male: [[Double]] = [
        [753.07, -10.83, 6.50, 14.10],
        [581.47, -10.83, 8.30, 14.94],
        [1004.82, -10.83, 6.52, 15.91],
        [-517.88, -10.83, 15.61, 19.11],
    ]
    private static let female: [[Double]] = [
        [584.90, -7.01, 5.72, 11.71],
        [575.77, -7.01, 6.60, 12.14],
        [710.25, -7.01, 6.54, 12.34],
        [511.83, -7.01, 9.07, 12.56],
    ]
}

/// Rounds halves upward, as the server's maths does.
func roundHalfUp(_ value: Double) -> Double {
    let down = value.rounded(.down)
    return value - down >= 0.5 ? down + 1 : down
}
