# Tempo for iPhone: build contract

**Answer:** all rules and storage live in the `TempoCore` package as small pure functions plus one
`Store`. SwiftUI screens only read models and call the store. Food (from nomnom, D44) is a module
beside training, never mixed into it. Read `docs/22` (data), `docs/18` and `docs/19` (logging, RPE)
and `docs/23` (food) for the meaning; this file fixes the names.

## Layout
| Folder in `TempoCore/Sources/TempoCore` | Holds |
|---|---|
| `Shared/` | `LocalDay`, `Move`, `MoveTraits`, `SetFact` (written; do not change) |
| `Rules/` | Training rules, pinned by `packages/fixtures/v1` |
| `Catalogue/` | Bundled moves, search, kit filter, starter plan, swaps, hurt |
| `Food/` | Food day, targets, breakdown maths, trend, pinned by `packages/fixtures/v2` |
| `Workout/` | `OpenWorkout` and its engine: the live session, as pure value functions |
| `Storage/` | GRDB schema, rows, `Store`, cache, import and export |

App target (`Tempo/`): `App/` (entry, `AppModel`), `Design/` (tokens, type, components), `Screens/<Area>/`.

## House rules
- Swift 6, complete concurrency checking, no warnings. GRDB is the only dependency. iOS 26, iPhone, portrait.
- Rules are pure: they take values and `today: LocalDay`. They never read a clock, a locale or the database.
- Rules return data, never display text. Text for people is written in the app target.
- Same-line braces, 4 spaces, always brace a control statement's body. Comments say why, not what.
- No em dashes anywhere. Copy is plain and kind: no shame, no "failed", no exclamation marks.
- Public API carries `public` and a one-line doc comment. Everything `Sendable`.

## Rules/ (names are fixed)
```swift
enum RecordKind: String, Codable, Sendable { case weight = "WEIGHT", e1rm = "E1RM", repsAtWeight = "REPS_AT_WEIGHT", reps = "REPS", hold = "HOLD" }
struct WeightReps: Codable, Sendable, Hashable { var weightKg: Double; var reps: Int }
struct LiftRecord: Codable, Sendable, Hashable {   // fixtures "records"
    var count, mostReps, mostRepsNoLoad, longestHoldSeconds: Int; var heaviestKg: Double; var bestE1rm: Double?
    var repsAtWeight: [WeightReps]
    init(); mutating func add(_ set: SetFact); init(sets: some Sequence<SetFact>)
}
enum Records  { static func e1rm(weightKg: Double, reps: Int) -> Double?
                static func judge(_ set: SetFact, move: MoveTraits, against: LiftRecord) -> [RecordKind] }
struct ReplaySet: Sendable { var id: String; var exercise: String; var seq: Int; var fact: SetFact }
struct ReplaySession: Sendable { var id: String; var localDay: LocalDay; var startedAt: Int64; var quiet: Bool; var sets: [ReplaySet] }
enum Replay   { static func run(sessions: [ReplaySession], moves: [String: MoveTraits]) -> ReplayResult }  // fields as in replay.json "out"
enum Volume   { static func kg(_ set: SetFact, move: MoveTraits) -> Double }
struct WeekSession: Sendable { var localDay: LocalDay; var weekGoalThen: Int }
enum Weeks    { static func trainedThisWeek(...), weeksTrained(...), backAtIt(...), weekGoalMetEver(...), daysSinceLast(...) }
struct StreakState: Sendable, Hashable { var count: Int; var missedLast: Bool; var keepBy: LocalDay? }
enum Streak   { static func state(today: LocalDay, weekGoal: Int, weekPlanDays: [Int], breakUntil: LocalDay?, sessionDays: [LocalDay]) -> StreakState }
enum Milestone: String, CaseIterable, Sendable { case first, firstpr, weekgoal, back, s10, s25, tonne, explorer }
struct MilestoneSession: Sendable { var localDay: LocalDay; var weekGoalThen: Int; var exercises: [String]; var volumeKg: Double; var records: Int }
enum Milestones { static func met(today: LocalDay, weekGoal: Int, sessions: [MilestoneSession]) -> [Milestone] }
struct PlannedSets: Sendable, Hashable, Codable { var sets: Int; var reps: Int?; var weightKg: Double? }
enum Prefill  { static func sets(move: MoveTraits, item: PlannedSets, lastSets: [SetFact], bestKg: Double?, nextBumpKg: Double?, quietDay: Bool) -> [SetFact] }
struct BumpBlock: Sendable { var exercise: String; var sets: [SetFact] }
enum Bumps    { static func next(feel: String, moves: [String: MoveTraits], weightSteps: [String: Double], blocks: [BumpBlock]) -> [String: Double] }
enum Defaults { static func weightStepKg(_ move: MoveTraits, override: Double?) -> Double; static func restSeconds(_ move: MoveTraits, override: Int?) -> Int }
enum Shorthand { static func parse(_ text: String, weighted: Bool, hold: Bool) -> Result<[SetFact], ShorthandError> }  // error raw values = fixture codes
enum Rpe      { static func snap(_ value: Double) -> Double }
```
Add parameters only when a fixture input needs one. The fixture is always right.

## Catalogue/
```swift
struct Catalogue: Sendable { let moves: [Move]                       // staples first, then by name
    static func bundled() throws -> Catalogue                       // Resources/moves.json via Bundle.module
    init(moves: [Move]); func adding(custom: [Move]) -> Catalogue
    subscript(slug: String) -> Move? { get }
    func search(_ text: String, muscle: String?, kit: [String]) -> [Move]   // every word matches name, muscle or equipment; under 4 ms
    static let androidIds: [String: String] }
enum Picks { static func starterPlan(goal: String, kit: [String], in: Catalogue) -> (name: String, items: [PickItem])
    static func swaps(for: String, kit: [String], exclude: [String], area: String?, limit: Int, in: Catalogue) -> [String]
    static func hurt(items: [PickItem], area: String, kit: [String], in: Catalogue) -> HurtResult }   // items + changes, as hurt.json "out"
struct PickItem: Sendable, Hashable, Codable { var slug: String; var sets: Int }
```

## Food/ (from nomnom)
```swift
enum FoodDay  { static let rolloverHour = 4; static func day(of: Date, in: TimeZone) -> LocalDay }   // wall-clock hour < 4 is yesterday, DST-safe
enum Sex: String { case female, male, average }; enum FoodGoal: String { case lose, keep, gain, track }
enum FoodPace: String { case gentle, steady, faster, lean }
struct BodyProfile: Codable, Sendable, Hashable { var sex: Sex; var birthYear: Int; var heightCm, weightKg: Double; var activity: Int; var goal: FoodGoal; var pace: FoodPace?; var noAutoTarget: Bool }
enum Targets  { static func estimateBurn(...) throws -> Double; static func allowedPaces(...) ; static func recommend(_ p: BodyProfile, age: Int) throws -> Recommendation
    static func age(birthYear: Int, today: LocalDay) -> Int          // year minus birth year minus 1: uncertain by one, so be cautious
    static func checkManual(kcal: Int, sex: Sex?, age: Int?, setByClinician: Bool) -> ManualTargetProblem? }
struct MealItem: Codable, Sendable, Hashable { var name: String; var kcal: Int }
struct MealOption, MealQuestion; struct MealAnswer: Codable { var question: Int; var option: Int }
struct Breakdown: Codable, Sendable, Hashable { items, questions, answers; estimateKcal; totalKcal }
//  editing one line moves the total by that line's change only; a typed total wins; a meal clamps to 0...10000
enum WeighIns { static func dayWeights(_:) -> [LocalDay: Double]     // latest measuredAt then id wins, deleted skipped
    static func trend(...) }                                          // 7-day average line
enum FoodStats { static func dayTotals(...), leftToday(...), average(...) }  // average skips days with no meals
```
Rewards never read a calorie number. Going over a target is shown in the same colour as being under.

## Workout/ (the live session)
```swift
struct DraftSet: Codable, Sendable, Hashable, Identifiable { let id: String /* becomes the set row id */; var weightKg: Double; var reps: Int /* seconds for holds */
    var rpe: Double?; var entered: EnteredWeight?; var edited: Bool; var doneSeq: Int?; var doneDay: LocalDay?; var doneAt: Int64?; var records: [RecordKind]; var isDone: Bool }
struct WorkoutBlock: Codable, Sendable, Hashable, Identifiable { let id: String; var exercise: String; var sets: [DraftSet] }
struct HoldTimer: Codable, Sendable, Hashable { var block: Int; var set: Int; var targetSeconds: Int; var startedAt: Date }
struct OpenWorkout: Codable, Sendable, Hashable, Identifiable { let id: String /* session id */; var startedAt: Date; var timeZone: String; var planId: String?; var planName: String?
    var quiet: Bool; var blocks: [WorkoutBlock]; var nextSeq: Int; var hold: HoldTimer? }
struct EnteredWeight: Codable, Sendable, Hashable { var value: Double; var unit: WeightUnit }
enum WeightUnit: String, Codable, Sendable, CaseIterable { case kg, lb
    func toKg(_ typed: Double) -> Double /* 3 decimals */; func fromKg(_ kg: Double) -> Double /* nearest 0.25 for lb, kg as stored */
    static func rounded(_ typed: Double) -> Double /* nearest 0.25 */ }
/// Everything a live session needs to know about one move, read once when the move joins the session.
struct MoveFacts: Codable, Sendable, Hashable { var move: MoveTraits; var record: LiftRecord /* earlier finished non-quiet sessions */; var lastSets: [SetFact]
    var bestKg: Double?; var bumpKg: Double?; var bumpWhy: String? /* rpe or easy */; var weightStepKg: Double?; var restSeconds: Int?; var machine: Machine? }
struct TickResult: Sendable { var records: [RecordKind]; var restSeconds: Int?; var next: SetPosition? }
struct SetPosition: Codable, Sendable, Hashable { var block: Int; var set: Int }
```
`OpenWorkout` has mutating functions ported from `Workout.kt`. They only touch this value, take `facts: [String: MoveFacts]` where a rule needs them, and
take the day and the instant as parameters: `tick`, `untick`, `adjustWeight(by:)`, `adjustReps(by:)`, `dialWeight(to:)`, `copy(_:to:)`, `setWeight`, `setReps`, `setRpe`, `logShorthand`,
`addSet`, `removeSet`, `swap`, `addMove`, `removeMove`, `moveBlock`, `startHold`, `stopHold`, `finishHoldIfDue`. `records` on every done set is recomputed
in tick order after an untick, a fix or a removed set. A running hold ends only when its own set is ticked, removed or swapped.
`Dial.swift` holds the rules behind the slides: `DialScale` (the stops of a number dial), `SlideToLog.logs` (when letting go counts) and `RestSlide.seconds`.
`Machine.swift` holds the weights a machine can be set to (D49). With one in the facts, `adjustWeight` and `dialWeight` land on its stops, `stepKg` is its usual gap,
and `fit(_:facts:)` moves the open sets nobody has touched onto it. `MachineReads` decodes the server's answer. In the app `MachineDesk` runs the reads and only `setMachine` changes a weight.
The views only turn points into these. A slide the system takes away ends with no speed and never logs.
In the app `WorkoutModel` owns the value: every edit saves, and once finishing or leaving starts nothing may write the session again. `progress` gives done and total. `SessionSummary.make(...)` builds the finish page from the workout,
the facts and the earlier session it is compared with.

## Storage/
`Store` is a `Sendable` struct over `AppDatabase` and the bundled `Catalogue`. Every call is `async throws`, runs off the main thread, and takes `now: Date` and
`zone: TimeZone` when it writes, so tests fix the clock. Tables are exactly `docs/22` plus the food tables below. Migrations: `v1-training`, `v1-food`, `v1-cache`, `v2-machine`.
Screens never see rows: they get the plain values here. After any write the app reads `snapshot` again; only the live workout skips that.

```swift
struct Person: Codable, Sendable, Hashable { let id: String; var displayName: String; var pronouns: String?; var figures: String /* mixed or like-me */; var avatar: String?
    var trainGoal: String; var kit: [String]; var unit: WeightUnit; var theme: String; var askRpe: Bool; var defaultPlanId: String? }
struct Plan: Codable, Sendable, Hashable, Identifiable { let id: String; var name: String; var items: [PlanLine] }
struct PlanLine: Codable, Sendable, Hashable, Identifiable { let id: String; var exercise: String; var sets: Int; var reps: Int?; var weightKg: Double?; var entered: EnteredWeight? }
struct MovePref: Codable, Sendable, Hashable { var weightStepKg: Double?; var restSeconds: Int?; var machine: Machine? }
struct DayFlag: Codable, Sendable, Hashable { var easy: Bool; var extraMoves: [String] }
struct Hurt: Codable, Sendable, Hashable { var area: String; var untilDay: LocalDay }
struct Snapshot: Sendable { var person: Person?; var weekGoal: Int; var plans: [Plan]; var week: [Int: String] /* ISO weekday to plan id */; var customMoves: [Move]; var prefs: [String: MovePref]
    var day: DayFlag; var hurt: Hurt?; var breakUntil: LocalDay? /* newest uncleared break, past or not */; var sessions: [SessionRow] /* finished, oldest first */
    var lifts: [String: LiftRow]; var milestones: [Milestone: LocalDay]; var open: OpenWorkout?; var food: FoodSnapshot }
struct SessionRow: Sendable, Hashable, Identifiable { let id: String; var localDay: LocalDay; var localHour: Int; var minutes: Int; var weekGoalThen: Int; var planId, planName: String?; var quiet: Bool; var feel: String?
    var exercises: [String]; var sets: Int; var reps: Int; var volumeKg: Double; var records: Int }
struct LiftRow: Sendable, Hashable { var record: LiftRecord; var sessions: Int; var lastDay: LocalDay; var lastSets: [SetFact] /* newest non-quiet session */; var bumpKg: Double?; var bumpWhy: String? }
struct FoodSnapshot: Sendable { var day: LocalDay /* food day */; var target: TargetRow?; var body: BodyProfile?; var meals: [Meal] /* this food day, newest first */
    var dayTotals: [LocalDay: Int] /* last 60 days */; var weighIns: [WeighIn] /* last 400 days, oldest first */; var repeats: [Meal] /* up to 12 recent, one per title */ }
```
| Call | Does |
|---|---|
| `snapshot(now:zone:)` | The whole app state in one read transaction. Under 30 ms at 800 sessions |
| `createPerson`, `updatePerson`, `setWeekGoal`, `savePlan`, `deletePlan`, `setWeekSlot`, `setDayFlag`, `setHurt`, `clearHurt`, `startBreak`, `endBreak`, `saveCustomMove`, `deleteCustomMove`, `setMovePref` | One fact each |
| `facts(for:day:)` | `[String: MoveFacts]` for the moves of a session |
| `saveOpen(_:)` | Upserts the open session, its ticked sets and the draft blob in one transaction; removes unticked rows. Under 50 ms |
| `finishOpen(_:at:)`, `leaveOpen(id:)`, `setFeel(session:feel:)` | Finish drops unticked sets and updates the cache for the moves touched |
| `session(id:)`, `lift(slug:)` | One session's sets in order with record kinds; one move's sessions, oldest first |
| `fixSet`, `deleteSet`, `deleteSession` | Edit the past; the cache follows |
| `rebuildCache()` | Everything derived, again, from facts |
| `addMeal`, `updateMeal`, `deleteMeal`, `restoreMeal`, `meals(on:)`, `addWeighIn`, `deleteWeighIn`, `restoreWeighIn`, `setTarget`, `clearTarget`, `saveBody` | Food |
| `exportJSON()`, `importAndroid(_:)`, `deleteEverything()` | Data in and out |

Food tables (all with the synced-row columns): `meal` (`occurred_at`, `time_zone`, `local_day` (food day), `title`, `kcal`, `estimate_kcal`,
`items` JSON, `questions` JSON, `answers` JSON, `source` = `typed`/`repeat`/`photo`/`described`, `client_request_id` unique per owner, `has_photo`),
`weigh_in` (`measured_at`, `time_zone`, `local_day` (food day), `weight_kg`, `entered_weight`, `entered_unit`, `source`), `food_target`
(`effective_from`, `kcal` (null means the target was cleared), `set_by_clinician`; newest row on or before a day wins), `body_profile` (one per person).
Meal reading (`Food/FoodReads.swift`, `Screens/Food/Reading/`) compiles into the app only with `FOOD_AI`, set for Debug (D45).
Food tables never feed records, weeks, streaks or milestones, and training never feeds calories.
