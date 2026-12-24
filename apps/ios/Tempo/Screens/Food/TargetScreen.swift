import SwiftUI
import TempoCore

/// The daily number: where it stands, and the three ways to have one or none.
struct FoodTargetScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL

    var body: some View {
        let food = app.app.food
        Page {
            BackBar {
                app.back()
            }
            ScreenTitle("Food target", note: "A guide, not a rule. Going over never costs you anything.")
            current(food)
                .padding(.top, 28)
            if let fresh = FoodTargets.fresher(food, today: app.today) {
                suggestion(fresh)
                    .padding(.top, 24)
            }
            VStack(alignment: .leading, spacing: 8) {
                way("sparkle", food.body == nil ? "Suggest a number" : "Work it out again", "Five short questions") {
                    app.sheet = .body
                }
                .accessibilityIdentifier("suggest-target")
                way("edit", "Type your own", "Your number, or your dietitian's") {
                    app.sheet = .foodTarget
                }
                .accessibilityIdentifier("type-target")
                if food.target != nil {
                    way("meal", "Just track", "Log food with no daily number") {
                        app.justTrack()
                    }
                    .accessibilityIdentifier("just-track")
                }
            }
            .padding(.top, 28)
            #if FOOD_AI
            ReadConsentToggle()
                .padding(.top, 20)
            #endif
            Text("Suggestions are estimates for healthy adults, not medical advice.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 32)
            Text("If food feels hard, Butterfly can help. It is free to call in Australia.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 12)
            LinkButton("Call 1800 33 4673") {
                if let url = URL(string: "tel:1800334673") {
                    openURL(url)
                }
            }
            .accessibilityLabel("Call the Butterfly helpline")
        }
    }

    @ViewBuilder private func current(_ food: FoodSnapshot) -> some View {
        if let target = food.target {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Copy.grouped(target.kcal))
                        .type(.poster)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("kcal a day")
                        .type(.body)
                        .foregroundStyle(palette.text2)
                }
                .accessibilityElement(children: .combine)
                Text(target.setByClinician ? "Set by your doctor or dietitian" : "Since \(Copy.long(target.effectiveFrom))")
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        } else {
            Text("No daily number. Home shows what you have eaten and nothing else.")
                .type(.body)
                .foregroundStyle(palette.text2)
        }
    }

    private func suggestion(_ fresh: TargetOption) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("At your latest weight, about \(Copy.grouped(fresh.targetKcal)) kcal fits your goal.")
                    .type(.body)
                TButton("Use \(Copy.grouped(fresh.targetKcal))", kind: .soft, small: true) {
                    app.saveTarget(fresh.targetKcal, byClinician: false, body: FoodTargets.current(app.app.food))
                }
                .accessibilityIdentifier("use-suggestion")
            }
        }
    }

    private func way(_ icon: String, _ title: String, _ note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Row(tile: .icon(icon), title: title, note: note)
        }
        .buttonStyle(.press)
    }
}

/// Target maths for the screens; the rules themselves live in `Targets`.
enum FoodTargets {
    /// The saved answers with the newest weigh-in as the weight.
    static func current(_ food: FoodSnapshot) -> BodyProfile? {
        guard var body = food.body else {
            return nil
        }
        if let last = food.weighIns.last {
            body.weightKg = last.weightKg
        }
        return body
    }

    /// The suggestion for the saved goal when it no longer matches the number in use.
    /// A doctor's number is never second-guessed.
    static func fresher(_ food: FoodSnapshot, today: LocalDay) -> TargetOption? {
        guard let target = food.target, !target.setByClinician, let body = current(food), body.goal != .track,
              let options = try? Targets.options(body, today: today, clinicianTarget: false),
              let option = options.suggestion(goal: body.goal, pace: body.pace), option.targetKcal != target.kcal else {
            return nil
        }
        return option
    }

    /// "about 0.25 kg a week"
    static func pace(_ kgPerWeek: Double, _ unit: WeightUnit) -> String {
        let amount = unit == .kg ? kgPerWeek : (unit.amount(kgPerWeek) * 10).rounded() / 10
        return "about \(Copy.number(amount)) \(unit.rawValue) a week"
    }
}

/// A typed daily number. Low ones, and any for a teen, need a doctor or dietitian behind them.
struct TargetSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var text = ""
    @State private var asks: ManualTargetProblem?
    @State private var declined = false

    var body: some View {
        let body = app.app.food.body
        SheetBody("Your daily number", note: "Between 800 and 6,000 kcal.") {
            TField(app.app.food.target.map { String($0.kcal) } ?? "2000", text: $text, keyboard: .numberPad, unit: "kcal a day", autofocus: true)
                .accessibilityIdentifier("target-kcal")
                .padding(.top, 20)
            if let asks, let kcal = Int(text) {
                Text(question(asks, kcal: kcal, sex: body?.sex))
                    .type(.body)
                    .padding(.top, 18)
                TButton("Yes, they set it", kind: .soft, fill: true) {
                    save(kcal, byClinician: true)
                }
                .accessibilityIdentifier("clinician-yes")
                .padding(.top, 16)
                TButton("No", kind: .ghost, fill: true) {
                    self.asks = nil
                    declined = true
                }
                .padding(.top, 10)
            } else {
                if declined {
                    Text("Your number stays as it was. Talk to a doctor before going lower.")
                        .type(.small)
                        .foregroundStyle(palette.text2)
                        .padding(.top, 14)
                }
                TButton("Save", fill: true) {
                    check(body)
                }
                .disabled(!(Int(text).map(Targets.manualRange.contains) ?? false))
                .accessibilityIdentifier("save-target")
                .padding(.top, 20)
            }
        }
        .onChange(of: text) {
            text = String(KcalText.clean(text).prefix(4))
            asks = nil
            if !text.isEmpty {
                declined = false
            }
        }
    }

    private func question(_ problem: ManualTargetProblem, kcal: Int, sex: Sex?) -> String {
        if problem == .underNineteen {
            return "Under 19, Tempo only keeps a number a doctor or dietitian gave. Did they set this one?"
        }
        return "\(Copy.grouped(kcal)) is under \(Copy.grouped(Targets.floorKcal(sex ?? .average))), the lowest Tempo suggests. Did a doctor or dietitian set it?"
    }

    private func check(_ body: BodyProfile?) {
        guard let kcal = Int(text) else {
            return
        }
        let age = body.map { Targets.age(birthYear: $0.birthYear, today: app.today) }
        switch Targets.checkManual(kcal: kcal, sex: body?.sex, age: age, setByClinician: false) {
        case .none:
            save(kcal, byClinician: false)
        case .outOfRange:
            break
        case .some(let problem):
            asks = problem
        }
    }

    private func save(_ kcal: Int, byClinician: Bool) {
        app.sheet = nil
        app.saveTarget(kcal, byClinician: byClinician)
    }
}
