import Foundation
import Testing
@testable import TempoCore

/// Replays every case of packages/fixtures/v2 through the food rules.
private enum JSON: Decodable, Equatable, CustomStringConvertible {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])

    init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let v = try? c.decode(Bool.self) {
            self = .bool(v)
        } else if let v = try? c.decode(Double.self) {
            self = .number(v)
        } else if let v = try? c.decode(String.self) {
            self = .string(v)
        } else if let v = try? c.decode([JSON].self) {
            self = .array(v)
        } else {
            self = .object(try c.decode([String: JSON].self))
        }
    }

    static func == (a: JSON, b: JSON) -> Bool {
        switch (a, b) {
        case (.null, .null): true
        case (.bool(let x), .bool(let y)): x == y
        case (.number(let x), .number(let y)): abs(x - y) <= 0.000001
        case (.string(let x), .string(let y)): x == y
        case (.array(let x), .array(let y)): x == y
        case (.object(let x), .object(let y)): x == y
        default: false
        }
    }

    var description: String {
        switch self {
        case .null: "null"
        case .bool(let v): "\(v)"
        case .number(let v): "\(v)"
        case .string(let v): "\"\(v)\""
        case .array(let v): "\(v)"
        case .object(let v): "\(v)"
        }
    }

    static func int(_ v: Int?) -> JSON { v.map { .number(Double($0)) } ?? .null }
    static func double(_ v: Double?) -> JSON { v.map { .number($0) } ?? .null }
    static func text(_ v: String?) -> JSON { v.map { .string($0) } ?? .null }
}

private let folder = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()  // Food
    .deletingLastPathComponent()  // TempoCoreTests
    .deletingLastPathComponent()  // Tests
    .deletingLastPathComponent()  // TempoCore
    .deletingLastPathComponent()  // ios
    .deletingLastPathComponent()  // apps
    .deletingLastPathComponent()  // repo root
    .appendingPathComponent("packages/fixtures/v2", isDirectory: true)

private struct Manifest: Decodable {
    let version: Int
    let files: [String: Int]
}

private struct Call: Decodable {
    let call: String
}

private struct Case: Decodable {
    let name: String
    let input: any Decoder
    let call: String
    let out: JSON

    enum CodingKeys: String, CodingKey { case name, input = "in", out }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        input = try c.superDecoder(forKey: .input)
        call = try Call(from: input).call
        out = try c.decode(JSON.self, forKey: .out)
    }
}

private struct FixtureFile: Decodable {
    let version: Int
    let cases: [Case]
}

private func decode<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
    let decoder = JSONDecoder()
    decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN")
    return try decoder.decode(type, from: Data(contentsOf: folder.appendingPathComponent(name)))
}

private func replay(_ file: String, _ run: (Case) throws -> JSON) throws {
    let fixture = try decode(FixtureFile.self, file)
    #expect(fixture.version == 2)
    #expect(!fixture.cases.isEmpty)
    for c in fixture.cases {
        let got = try run(c)
        #expect(got == c.out, "\(file) \(c.name)")
    }
}

private func code(_ error: any Error) -> String {
    switch error {
    case let e as TargetError:
        switch e {
        case .ageOutOfRange: "age_out_of_range"
        case .birthYearOutOfRange: "birth_year_out_of_range"
        case .heightOutOfRange: "height_out_of_range"
        case .weightOutOfRange: "weight_out_of_range"
        case .activityOutOfRange: "activity_out_of_range"
        case .underNineteen: "under_19"
        case .lossPaceNotAllowed: "loss_pace_not_allowed"
        case .unknownGainPace: "unknown_gain_pace"
        }
    case let e as PaceError:
        switch e {
        case .paceDoesNotMatchGoal: "pace_does_not_match_goal"
        case .noLossForBody: "no_loss_for_body"
        case .lossPaceNotSuggested: "loss_pace_not_suggested"
        }
    case let e as MealError:
        switch e {
        case .kcalOutOfRange: "kcal_out_of_range"
        case .answerEveryQuestion: "answer_every_question"
        case .noFood: "no_food"
        case .badName: "bad_name"
        case .tooManyItems: "too_many_items"
        }
    default: "unexpected \(error)"
    }
}

private func attempt(_ run: () throws -> JSON) -> JSON {
    do {
        return try run()
    } catch {
        return .object(["error": .string(code(error))])
    }
}

private func reason(_ r: NoTargetReason?) -> JSON {
    switch r {
    case .noAutoTarget: "no_auto_target".json
    case .underNineteen: "under_19".json
    case .justTrack: "just_track".json
    case nil: .null
    }
}

private extension String {
    var json: JSON { .string(self) }
}

private struct ProfileIn: Decodable {
    let sex: Sex
    let age: Int?
    let birth_year: Int?
    let height_cm: Double
    let weight_kg: Double
    let activity: Int
    let goal: FoodGoal?
    let pace: FoodPace?
    let no_auto_target: Bool
    let today: LocalDay?
    let clinician_target: Bool?

    var profile: BodyProfile {
        BodyProfile(
            sex: sex, birthYear: birth_year ?? 0, heightCm: height_cm, weightKg: weight_kg, activity: activity,
            goal: goal ?? .keep, pace: pace, noAutoTarget: no_auto_target
        )
    }
}

private struct AgeIn: Decodable {
    let birth_year: Int
    let today: LocalDay
}

private struct DayIn: Decodable {
    let instant: Int64
    let zone: String?
    let now: Int64?
}

private struct ManualIn: Decodable {
    let kcal: Int?
    let sex: Sex?
    let age: Int?
    let set_by_clinician: Bool?
    let rows: [TargetRow]?
    let day: LocalDay?
    let today: LocalDay?
}

private struct MealIn: Decodable {
    let draft: MealDraft?
    let choices: [Int]?
    let kcal_override: Int?
    let items: [MealItem]?
    let stored_kcal: Int?
    let stored_items: [MealItem]?
    let kcal: Int?
}

private struct DayKg: Decodable {
    let day: LocalDay
    let kg: Double
}

private struct WeighInput: Decodable {
    let rows: [WeighIn]?
    let today: LocalDay?
    let kg: Double?
}

private struct StatsIn: Decodable {
    let days: [DayKg]?
    let meals: [FoodMeal]?
    let from: LocalDay?
    let to: LocalDay?
    let eaten: Int?
    let target: Int?
    let goal: FoodGoal?
}

private func date(_ ms: Int64) -> Date {
    Date(timeIntervalSince1970: Double(ms) / 1000)
}

private func items(_ list: [MealItem]) -> JSON {
    .array(list.map { .object(["name": .string($0.name), "kcal": .int($0.kcal)]) })
}

private func draftJSON(_ d: MealDraft) -> JSON {
    .object([
        "is_food": .bool(d.isFood), "title": .string(d.title), "estimate_kcal": .int(d.estimateKcal), "items": items(d.items),
        "questions": .array(d.questions.map { q in
            .object([
                "id": .string(q.id), "text": .string(q.text), "default_index": .int(q.defaultIndex),
                "options": .array(q.options.map { .object(["label": .string($0.label), "kcal_delta": .int($0.kcalDelta)]) }),
            ])
        }),
    ])
}

private func row(_ r: TargetRow?) -> JSON {
    guard let r else {
        return .null
    }
    return .object(["effective_from": .string(r.effectiveFrom.description), "kcal": .int(r.kcal), "set_by_clinician": .bool(r.setByClinician)])
}

@Suite("Food fixtures v2")
struct FoodFixturesTests {
    @Test("Every file matches the manifest and there are at least 400 cases")
    func manifest() throws {
        let manifest = try decode(Manifest.self, "manifest.json")
        #expect(manifest.version == 2)
        #expect(manifest.files.count == 7)
        var total = 0
        for (name, count) in manifest.files {
            let file = try decode(FixtureFile.self, name)
            #expect(file.cases.count == count, "\(name)")
            #expect(Set(file.cases.map(\.name)).count == count, "duplicate case names in \(name)")
            total += count
        }
        #expect(total >= 400)
    }

    @Test func targets() throws {
        try replay("food_targets.json") { c in
            if c.call == "age" {
                let i = try AgeIn(from: c.input)
                return .object(["age": .int(Targets.age(birthYear: i.birth_year, today: i.today))])
            }
            let i = try ProfileIn(from: c.input)
            switch c.call {
            case "recommend":
                return attempt {
                    switch try Targets.recommend(i.profile, age: i.age!) {
                    case .none(let why):
                        return .object(["kind": "none".json, "reason": reason(why)])
                    case .target(let t):
                        return .object([
                            "kind": "target".json, "burn_kcal": .number(t.burnKcal), "target_kcal": .int(t.targetKcal),
                            "target_kj": .int(t.targetKj), "pace_kg_per_week": .double(t.paceKgPerWeek),
                            "floor_applied": .bool(t.floorApplied), "cap_applied": .bool(t.capApplied),
                        ])
                    }
                }
            case "estimate_burn":
                return attempt { .object(["burn_kcal": .number(try Targets.estimateBurn(i.profile, age: i.age!))]) }
            default:
                return attempt {
                    let o = try Targets.options(i.profile, today: i.today!, clinicianTarget: i.clinician_target!)
                    return .object([
                        "none": reason(o.none), "burn_kcal": .int(o.burnKcal), "default_lose_pace": .text(o.defaultLosePace?.rawValue),
                        "options": .array(o.options.map {
                            .object([
                                "goal": .string($0.goal.rawValue), "pace": .text($0.pace?.rawValue), "target_kcal": .int($0.targetKcal),
                                "target_kj": .int($0.targetKj), "kg_per_week": .double($0.kgPerWeek),
                                "floor_applied": .bool($0.floorApplied), "cap_applied": .bool($0.capApplied),
                            ])
                        }),
                    ])
                }
            }
        }
    }

    @Test func paces() throws {
        try replay("food_paces.json") { c in
            let i = try ProfileIn(from: c.input)
            if c.call == "allowed_paces" {
                return attempt {
                    let p = try Targets.allowedPaces(i.profile, age: i.age!)
                    return .object([
                        "lose": .array(p.lose.map { .string($0.rawValue) }), "gain": .array(p.gain.map { .string($0.rawValue) }),
                        "can_lose": .bool(p.canLose),
                    ])
                }
            }
            return attempt {
                let options = try Targets.options(i.profile, today: i.today!, clinicianTarget: i.clinician_target!)
                let pace = try Targets.resolvePace(goal: i.goal!, pace: i.pace, options: options)
                return .object([
                    "pace": .text(pace?.rawValue),
                    "suggestion_kcal": .int(options.suggestion(goal: i.goal!, pace: pace)?.targetKcal),
                ])
            }
        }
    }

    @Test func day() throws {
        try replay("food_day.json") { c in
            let i = try DayIn(from: c.input)
            if c.call == "not_ahead" {
                let kept = FoodDay.notAhead(date(i.instant), now: date(i.now!))
                return .object(["instant": .number((kept.timeIntervalSince1970 * 1000).rounded())])
            }
            let zone = try #require(TimeZone(identifier: i.zone!))
            return .object(["day": .string(FoodDay.day(of: date(i.instant), in: zone).description)])
        }
    }

    @Test func manualTarget() throws {
        try replay("food_manual_target.json") { c in
            let i = try ManualIn(from: c.input)
            switch c.call {
            case "check_manual":
                let problem = Targets.checkManual(kcal: i.kcal!, sex: i.sex, age: i.age, setByClinician: i.set_by_clinician!)
                let text: String? = switch problem {
                case .outOfRange: "out_of_range"
                case .belowFloor: "below_floor"
                case .underNineteen: "under_19"
                case nil: nil
                }
                return .object(["problem": .text(text)])
            case "live":
                return .object(["target": row(Targets.live(i.rows!, on: i.day!))])
            default:
                return .object(["row": row(Targets.applySuggestion(i.kcal!, to: i.rows!, today: i.today!))])
            }
        }
    }

    @Test func meals() throws {
        try replay("food_meal.json") { c in
            if c.call == "normalize" {
                return draftJSON(Meals.normalize(try RawMeal(from: c.input)))
            }
            let i = try MealIn(from: c.input)
            return attempt {
                switch c.call {
                case "meal_kcal":
                    return .object(["kcal": .int(try Meals.kcal(i.draft!, choices: i.choices!, override: i.kcal_override))])
                case "logged_kcal":
                    let logged = try Meals.loggedKcal(i.draft!, choices: i.choices!, override: i.kcal_override, items: i.items)
                    let breakdown = try Breakdown(draft: i.draft!, choices: i.choices!, override: i.kcal_override, items: i.items)
                    #expect(breakdown.totalKcal == logged, "\(c.name)")
                    return .object(["kcal": .int(logged)])
                case "updated_kcal":
                    return .object(["kcal": .int(try Meals.updatedKcal(
                        stored: i.stored_kcal!, storedItems: i.stored_items!, kcal: i.kcal, items: i.items
                    ))])
                default:
                    return .object(["items": items(try Meals.cleanItems(i.items!))])
                }
            }
        }
    }

    @Test func weighIns() throws {
        try replay("food_weigh.json") { c in
            let i = try WeighInput(from: c.input)
            switch c.call {
            case "day_weights":
                let days = WeighIns.dayWeights(i.rows!).sorted { $0.key < $1.key }
                return .object(["days": .array(days.map { .object(["day": .string($0.key.description), "kg": .number($0.value)]) })])
            case "week_change":
                return .object(["kg": .double(WeighIns.weekChange(i.rows!, today: i.today!))])
            default:
                return .object(["ok": .bool(WeighIns.validKg.contains(i.kg!))])
            }
        }
    }

    @Test func averages() throws {
        try replay("food_average.json") { c in
            let i = try StatsIn(from: c.input)
            switch c.call {
            case "trend":
                let weights = Dictionary(uniqueKeysWithValues: i.days!.map { ($0.day, $0.kg) })
                let points = WeighIns.trend(weights, from: i.from!, to: i.to!)
                return .object(["points": .array(points.map { .object(["day": .string($0.day.description), "kg": .number($0.kg)]) })])
            case "day_totals":
                let totals = FoodStats.dayTotals(i.meals!).sorted { $0.key < $1.key }
                return .object(["days": .array(totals.map { .object(["day": .string($0.key.description), "kcal": .int($0.value)]) })])
            case "average":
                return .object(["kcal": .double(FoodStats.average(FoodStats.dayTotals(i.meals!), from: i.from!, to: i.to!))])
            default:
                return .object(["kcal": .int(FoodStats.leftToday(eaten: i.eaten!, target: i.target, goal: i.goal))])
            }
        }
    }

    @Test("A line edit moves a typed total by that line's change only")
    func breakdownEdits() {
        var meal = Breakdown(items: [MealItem(name: "Rice", kcal: 200)], questions: [], answers: [], estimateKcal: 200, totalKcal: 200)
        meal.setTotal(450)
        meal.setItems([MealItem(name: "Rice", kcal: 250)])
        #expect(meal.totalKcal == 500)
        meal.setTotal(20_000)
        #expect(meal.totalKcal == 10_000)
        meal.setTotal(10)
        meal.setItems([])
        #expect(meal.totalKcal == 0)
    }

    @Test("A long name is cut by the server's count, never through a character")
    func cutNames() {
        #expect(Meals.cut("Rice", to: 60) == "Rice")
        #expect(Meals.cut(String(repeating: "a", count: 61), to: 60).count == 60)
        // The emoji takes two units, so only half of it would fit.
        #expect(Meals.cut(String(repeating: "a", count: 59) + "\u{1F35C}", to: 60) == String(repeating: "a", count: 59))
        #expect(Meals.cut("\u{1F35C}\u{1F35C}", to: 4) == "\u{1F35C}\u{1F35C}")
    }
}
