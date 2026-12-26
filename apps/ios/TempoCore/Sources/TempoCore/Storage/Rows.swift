import Foundation
import GRDB

/// A row that syncs. The store fills in everything but the id when it writes.
protocol SyncedRow: Codable, FetchableRecord, PersistableRecord, Sendable {
    var id: String { get }
    var ownerId: String { get set }
    var createdBy: String { get set }
    var createdAt: Int64 { get set }
    var updatedAt: Int64 { get set }
    var deletedAt: Int64? { get set }
}

extension SyncedRow {
    static var databaseColumnDecodingStrategy: DatabaseColumnDecodingStrategy { .convertFromSnakeCase }
    static var databaseColumnEncodingStrategy: DatabaseColumnEncodingStrategy { .convertToSnakeCase }

    /// Rows that are not deleted.
    static var live: QueryInterfaceRequest<Self> {
        filter(Column("deleted_at") == nil)
    }
}

/// A day column's text back into a day; a bad value is an error, never a guess.
func storedDay(_ text: String) throws -> LocalDay {
    guard let day = LocalDay(text) else {
        throw StoreError.corrupt("day \(text)")
    }
    return day
}

private func entered(_ weight: Double?, _ unit: WeightUnit?) -> EnteredWeight? {
    guard let weight, let unit else {
        return nil
    }
    return EnteredWeight(value: weight, unit: unit)
}

struct PersonRow: SyncedRow {
    static let databaseTableName = "person"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var displayName: String
    var pronouns: String?
    var figures: String
    var avatar: String?
    var trainGoal: String
    var kit: [String]
    var unit: WeightUnit
    var theme: String
    var askRpe: Bool
    var defaultPlanId: String?

    init(_ p: Person) {
        id = p.id
        displayName = p.displayName
        pronouns = p.pronouns
        figures = p.figures
        avatar = p.avatar
        trainGoal = p.trainGoal
        kit = p.kit
        unit = p.unit
        theme = p.theme
        askRpe = p.askRpe
        defaultPlanId = p.defaultPlanId
    }

    var value: Person {
        Person(
            id: id, displayName: displayName, pronouns: pronouns, figures: figures, avatar: avatar, trainGoal: trainGoal,
            kit: kit, unit: unit, theme: theme, askRpe: askRpe, defaultPlanId: defaultPlanId
        )
    }
}

struct GoalChangeRow: SyncedRow {
    static let databaseTableName = "goal_change"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var localDay: String
    var weekGoal: Int
}

struct CustomMoveRow: SyncedRow {
    static let databaseTableName = "custom_move"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var slug: String
    var name: String
    var muscle: String
    var equipment: String
    var baseKg: Double
    var reps: Int
    var hold: Bool
    var assisted: Bool
    var seated: Bool
    var cues: [String]

    init(id: String, slug: String, move: Move) {
        self.id = id
        self.slug = slug
        name = move.name
        muscle = move.muscle
        equipment = move.equipment
        baseKg = move.baseKg
        reps = move.reps
        hold = move.hold
        assisted = move.assisted
        seated = move.seated
        cues = move.cues
    }

    /// Whoever made the move has what it needs, so it fits every kit. Only the seated setup asks for more.
    private static let anyKit = ["Full gym", "Home dumbbells", "Bands", "No equipment"]

    var value: Move {
        Move(
            slug: slug, name: name, muscle: muscle, equipment: equipment, hold: hold, reps: reps, baseKg: baseKg,
            assisted: assisted, cues: cues, seated: seated, kit: Self.anyKit + (seated ? ["Seated setup"] : [])
        )
    }
}

struct MovePrefRow: SyncedRow {
    static let databaseTableName = "move_pref"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var exercise: String
    var weightStepKg: Double?
    var restSeconds: Int?
    var machine: Machine?

    var value: MovePref {
        MovePref(weightStepKg: weightStepKg, restSeconds: restSeconds, machine: machine)
    }
}

struct DayFlagRow: SyncedRow {
    static let databaseTableName = "day_flag"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var localDay: String
    var easy: Bool
    var extraMoves: [String]

    var value: DayFlag {
        DayFlag(easy: easy, extraMoves: extraMoves)
    }
}

struct HurtRow: SyncedRow {
    static let databaseTableName = "hurt"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var area: String
    var untilDay: String
    var clearedAt: Int64?
}

struct BreakRow: SyncedRow {
    static let databaseTableName = "break"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var untilDay: String
    var clearedAt: Int64?
}

struct PlanRow: SyncedRow {
    static let databaseTableName = "plan"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var name: String
}

struct PlanItemRow: SyncedRow {
    static let databaseTableName = "plan_item"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var planId: String
    var position: Int
    var exercise: String
    var sets: Int
    var reps: Int?
    var weightKg: Double?
    var enteredWeight: Double?
    var enteredUnit: WeightUnit?

    init(_ line: PlanLine, planId: String, position: Int) {
        id = line.id
        self.planId = planId
        self.position = position
        exercise = line.exercise
        sets = line.sets
        reps = line.reps
        weightKg = line.weightKg
        enteredWeight = line.entered?.value
        enteredUnit = line.entered?.unit
    }

    var value: PlanLine {
        PlanLine(
            id: id, exercise: exercise, sets: sets, reps: reps, weightKg: weightKg,
            entered: entered(enteredWeight, enteredUnit)
        )
    }
}

struct WeekSlotRow: SyncedRow {
    static let databaseTableName = "week_slot"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var weekday: Int
    var planId: String
}

struct MealRow: SyncedRow {
    static let databaseTableName = "meal"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var occurredAt: Int64
    var timeZone: String
    var localDay: String
    var title: String
    var kcal: Int
    var estimateKcal: Int
    var items: [MealItem]
    var questions: [MealQuestion]
    var answers: [MealAnswer]
    var source: MealSource
    var clientRequestId: String
    var hasPhoto: Bool

    /// Takes over everything a person can change; the time it happened stays.
    mutating func apply(_ meal: Meal) {
        title = meal.title
        kcal = meal.breakdown.totalKcal
        estimateKcal = meal.breakdown.estimateKcal
        items = meal.breakdown.items
        questions = meal.breakdown.questions
        answers = meal.breakdown.answers
        source = meal.source
        hasPhoto = meal.hasPhoto
    }

    func value() throws -> Meal {
        let breakdown = Breakdown(
            items: items, questions: questions, answers: answers, estimateKcal: estimateKcal, totalKcal: kcal
        )
        return Meal(
            id: id, occurredAt: occurredAt, localDay: try storedDay(localDay), title: title, breakdown: breakdown,
            source: source, hasPhoto: hasPhoto
        )
    }
}

struct WeighInRow: SyncedRow {
    static let databaseTableName = "weigh_in"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var measuredAt: Int64
    var timeZone: String
    var localDay: String
    var weightKg: Double
    var enteredWeight: Double?
    var enteredUnit: WeightUnit?
    var source: String

    func value() throws -> WeighIn {
        WeighIn(
            id: id, measuredAt: measuredAt, localDay: try storedDay(localDay), weightKg: weightKg,
            deleted: deletedAt != nil
        )
    }
}

struct FoodTargetRow: SyncedRow {
    static let databaseTableName = "food_target"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var effectiveFrom: String
    /// Nil means the target was cleared from that day.
    var kcal: Int?
    var setByClinician: Bool

    func value() throws -> TargetRow? {
        guard let kcal else {
            return nil
        }
        return TargetRow(effectiveFrom: try storedDay(effectiveFrom), kcal: kcal, setByClinician: setByClinician)
    }
}

struct BodyProfileRow: SyncedRow {
    static let databaseTableName = "body_profile"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var sex: Sex
    var birthYear: Int
    var heightCm: Double
    var weightKg: Double
    var activity: Int
    var goal: FoodGoal
    var pace: FoodPace?
    var noAutoTarget: Bool

    init(id: String, body: BodyProfile) {
        self.id = id
        sex = body.sex
        birthYear = body.birthYear
        heightCm = body.heightCm
        weightKg = body.weightKg
        activity = body.activity
        goal = body.goal
        pace = body.pace
        noAutoTarget = body.noAutoTarget
    }

    var value: BodyProfile {
        BodyProfile(
            sex: sex, birthYear: birthYear, heightCm: heightCm, weightKg: weightKg, activity: activity, goal: goal,
            pace: pace, noAutoTarget: noAutoTarget
        )
    }
}
