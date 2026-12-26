import Foundation

/// The phone's one person.
public struct Person: Codable, Sendable, Hashable {
    public let id: String
    public var displayName: String
    public var pronouns: String?
    /// `mixed` or `like-me`: which drawings the app prefers.
    public var figures: String
    public var avatar: String?
    public var trainGoal: String
    public var kit: [String]
    public var unit: WeightUnit
    public var theme: String
    public var askRpe: Bool
    public var defaultPlanId: String?

    public init(
        id: String, displayName: String, pronouns: String? = nil, figures: String = "mixed", avatar: String? = nil,
        trainGoal: String, kit: [String], unit: WeightUnit = .kg, theme: String, askRpe: Bool = true, defaultPlanId: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.pronouns = pronouns
        self.figures = figures
        self.avatar = avatar
        self.trainGoal = trainGoal
        self.kit = kit
        self.unit = unit
        self.theme = theme
        self.askRpe = askRpe
        self.defaultPlanId = defaultPlanId
    }
}

/// One line of a plan. Empty reps or weight means "prefill from last time".
public struct PlanLine: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public var exercise: String
    public var sets: Int
    public var reps: Int?
    public var weightKg: Double?
    public var entered: EnteredWeight?

    public init(id: String, exercise: String, sets: Int = 3, reps: Int? = nil, weightKg: Double? = nil, entered: EnteredWeight? = nil) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
        self.reps = reps
        self.weightKg = weightKg
        self.entered = entered
    }
}

public struct Plan: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public var name: String
    public var items: [PlanLine]

    public init(id: String, name: String, items: [PlanLine]) {
        self.id = id
        self.name = name
        self.items = items
    }
}

/// A person's own weight step and rest time for one move.
public struct MovePref: Codable, Sendable, Hashable {
    public var weightStepKg: Double?
    public var restSeconds: Int?
    public var machine: Machine?

    /// A machine's settings take precedence over a chosen weight step.
    public var stepKg: Double? { machine?.stepKg ?? weightStepKg }

    public init(weightStepKg: Double? = nil, restSeconds: Int? = nil, machine: Machine? = nil) {
        self.weightStepKg = weightStepKg
        self.restSeconds = restSeconds
        self.machine = machine
    }
}

/// Choices that hold for one day only.
public struct DayFlag: Codable, Sendable, Hashable {
    public var easy: Bool
    public var extraMoves: [String]

    public init(easy: Bool = false, extraMoves: [String] = []) {
        self.easy = easy
        self.extraMoves = extraMoves
    }
}

public struct Hurt: Codable, Sendable, Hashable {
    public var area: String
    public var untilDay: LocalDay

    public init(area: String, untilDay: LocalDay) {
        self.area = area
        self.untilDay = untilDay
    }
}

/// One finished session in a list.
public struct SessionRow: Sendable, Hashable, Identifiable {
    public let id: String
    public var localDay: LocalDay
    public var localHour: Int
    public var minutes: Int
    public var weekGoalThen: Int
    public var planId: String?
    public var planName: String?
    public var quiet: Bool
    public var feel: String?
    /// In the order they were done, each once.
    public var exercises: [String]
    public var sets: Int
    /// Hold seconds are not reps.
    public var reps: Int
    public var volumeKg: Double
    public var records: Int

    public init(
        id: String, localDay: LocalDay, localHour: Int, minutes: Int, weekGoalThen: Int, planId: String? = nil, planName: String? = nil,
        quiet: Bool = false, feel: String? = nil, exercises: [String], sets: Int, reps: Int, volumeKg: Double, records: Int
    ) {
        self.id = id
        self.localDay = localDay
        self.localHour = localHour
        self.minutes = minutes
        self.weekGoalThen = weekGoalThen
        self.planId = planId
        self.planName = planName
        self.quiet = quiet
        self.feel = feel
        self.exercises = exercises
        self.sets = sets
        self.reps = reps
        self.volumeKg = volumeKg
        self.records = records
    }
}

/// What is known about one move across finished sessions.
public struct LiftRow: Sendable, Hashable {
    public var record: LiftRecord
    public var sessions: Int
    public var lastDay: LocalDay
    /// The newest non-quiet session's sets.
    public var lastSets: [SetFact]
    public var bumpKg: Double?
    public var bumpWhy: String?

    public init(record: LiftRecord, sessions: Int, lastDay: LocalDay, lastSets: [SetFact], bumpKg: Double? = nil, bumpWhy: String? = nil) {
        self.record = record
        self.sessions = sessions
        self.lastDay = lastDay
        self.lastSets = lastSets
        self.bumpKg = bumpKg
        self.bumpWhy = bumpWhy
    }
}

/// One set of a finished session, with the bests it was.
public struct LoggedSet: Sendable, Hashable, Identifiable {
    public let id: String
    public var sessionId: String
    public var exercise: String
    public var block: Int
    public var fact: SetFact
    public var entered: EnteredWeight?
    public var records: [RecordKind]

    public init(id: String, sessionId: String, exercise: String, block: Int, fact: SetFact, entered: EnteredWeight? = nil, records: [RecordKind] = []) {
        self.id = id
        self.sessionId = sessionId
        self.exercise = exercise
        self.block = block
        self.fact = fact
        self.entered = entered
        self.records = records
    }
}

/// One session of one move, for the move's own page.
public struct LiftSession: Sendable, Hashable, Identifiable {
    /// The session's id.
    public let id: String
    public var localDay: LocalDay
    public var quiet: Bool
    public var sets: [LoggedSet]

    public init(id: String, localDay: LocalDay, quiet: Bool, sets: [LoggedSet]) {
        self.id = id
        self.localDay = localDay
        self.quiet = quiet
        self.sets = sets
    }
}

public enum MealSource: String, Codable, Sendable {
    case typed, `repeat`, photo, described
}

/// One thing eaten. Calories only.
public struct Meal: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    /// UTC milliseconds.
    public var occurredAt: Int64
    /// The food day, which rolls over at 4 am.
    public var localDay: LocalDay
    public var title: String
    public var breakdown: Breakdown
    public var source: MealSource
    public var hasPhoto: Bool

    public init(id: String, occurredAt: Int64, localDay: LocalDay, title: String, breakdown: Breakdown, source: MealSource, hasPhoto: Bool = false) {
        self.id = id
        self.occurredAt = occurredAt
        self.localDay = localDay
        self.title = title
        self.breakdown = breakdown
        self.source = source
        self.hasPhoto = hasPhoto
    }

    public var kcal: Int { breakdown.totalKcal }
}

/// Everything the food screens show.
public struct FoodSnapshot: Sendable, Hashable {
    /// The current food day.
    public var day: LocalDay
    /// The target live today, or nil when there is none.
    public var target: TargetRow?
    public var body: BodyProfile?
    /// This food day's meals, newest first.
    public var meals: [Meal]
    /// The last 60 food days that have a meal.
    public var dayTotals: [LocalDay: Int]
    /// The last 400 days, oldest first.
    public var weighIns: [WeighIn]
    /// Up to 12 recent meals, one per title, newest first.
    public var repeats: [Meal]

    public init(
        day: LocalDay, target: TargetRow? = nil, body: BodyProfile? = nil, meals: [Meal] = [], dayTotals: [LocalDay: Int] = [:],
        weighIns: [WeighIn] = [], repeats: [Meal] = []
    ) {
        self.day = day
        self.target = target
        self.body = body
        self.meals = meals
        self.dayTotals = dayTotals
        self.weighIns = weighIns
        self.repeats = repeats
    }
}

/// The whole app state the screens read, taken in one database read.
public struct Snapshot: Sendable, Hashable {
    /// Nil before the first run is finished.
    public var person: Person?
    public var weekGoal: Int
    public var plans: [Plan]
    /// ISO weekday (1 = Monday) to plan id. A missing day is a rest day.
    public var week: [Int: String]
    public var customMoves: [Move]
    /// Deleted moves of their own. Sets and plans can still name them.
    public var retiredMoves: [Move]
    public var prefs: [String: MovePref]
    /// Today's own choices.
    public var day: DayFlag
    /// Nil when nothing hurts today.
    public var hurt: Hurt?
    /// The newest break nobody ended, even when its last day has passed.
    public var breakUntil: LocalDay?
    /// Finished sessions, oldest first.
    public var sessions: [SessionRow]
    public var lifts: [String: LiftRow]
    public var milestones: [Milestone: LocalDay]
    public var medals: [MedalProgress]
    public var open: OpenWorkout?
    public var progress: ProgressFacts
    public var food: FoodSnapshot

    public init(
        person: Person? = nil, weekGoal: Int = 3, plans: [Plan] = [], week: [Int: String] = [:], customMoves: [Move] = [],
        retiredMoves: [Move] = [], prefs: [String: MovePref] = [:], day: DayFlag = DayFlag(), hurt: Hurt? = nil, breakUntil: LocalDay? = nil,
        sessions: [SessionRow] = [], lifts: [String: LiftRow] = [:], milestones: [Milestone: LocalDay] = [:],
        medals: [MedalProgress] = [], open: OpenWorkout? = nil, progress: ProgressFacts = ProgressFacts(), food: FoodSnapshot
    ) {
        self.person = person
        self.weekGoal = weekGoal
        self.plans = plans
        self.week = week
        self.customMoves = customMoves
        self.retiredMoves = retiredMoves
        self.prefs = prefs
        self.day = day
        self.hurt = hurt
        self.breakUntil = breakUntil
        self.sessions = sessions
        self.lifts = lifts
        self.milestones = milestones
        self.medals = medals
        self.open = open
        self.progress = progress
        self.food = food
    }
}
