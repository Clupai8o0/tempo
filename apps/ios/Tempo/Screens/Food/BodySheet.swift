import SwiftUI
import TempoCore

/// The questions behind a suggested number: goal, health, body, day to day, then the number itself.
struct BodySheet: View {
    @Environment(AppModel.self) private var app
    @State private var answers = BodyAnswers()
    @State private var step = Step.goal
    @State private var problem: String?
    @State private var clinicianText = ""

    enum Step: Int, CaseIterable {
        case goal, health, about, activity, result
    }

    var body: some View {
        SheetBody(title, note: note) {
            question
                .padding(.top, 20)
            if let problem {
                Text(problem)
                    .type(.small)
                    .foregroundStyle(app.palette.danger)
                    .padding(.top, 14)
            }
            if step != .result {
                TButton(step == .activity && answers.goal != .track ? "See my number" : "Next", fill: true, action: next)
                    .disabled(!answered)
                    .accessibilityIdentifier("body-next")
                    .padding(.top, 26)
            }
            if step != .goal {
                LinkButton("Back") {
                    problem = nil
                    step = Step(rawValue: step.rawValue - 1) ?? .goal
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
        }
        .onAppear {
            answers = BodyAnswers(FoodTargets.current(app.app.food), weighed: app.app.food.weighIns.last?.weightKg, unit: app.unit)
        }
    }

    // MARK: Questions

    @ViewBuilder private var question: some View {
        switch step {
        case .goal:
            ChoiceRows(options: [
                .init(value: FoodGoal.lose, icon: "arrow", title: "Lose weight", note: "Eat a bit less"),
                .init(value: .keep, icon: "scale", title: "Keep my weight", note: "Stay steady"),
                .init(value: .gain, icon: "plus", title: "Gain weight", note: "Build up"),
                .init(value: .track, icon: "meal", title: "Just track", note: "No daily number"),
            ], picked: answers.goal) { goal in
                if goal != answers.goal {
                    answers.goal = goal
                    answers.pace = nil
                }
            }
        case .health:
            HealthQuestion(answers: $answers)
        case .about:
            AboutQuestion(answers: $answers, unit: app.unit)
        case .activity:
            ChoiceRows(options: [
                .init(value: 1, icon: "home", title: "Mostly sitting", note: "Errands and chores, little exercise"),
                .init(value: 2, icon: "body", title: "Some walking", note: "About an hour a day, or a job on your feet"),
                .init(value: 3, icon: "flame", title: "Active", note: "About two hours a day of walking and sport"),
                .init(value: 4, icon: "bolt", title: "Very active", note: "Hard physical work, or two hours of hard training"),
            ], picked: answers.activity) { level in
                answers.activity = level
            }
        case .result:
            if let body = answers.body {
                BodyResult(profile: body, answers: $answers)
            }
        }
    }

    private var title: String {
        switch step {
        case .goal: "What's the goal?"
        case .health: "Do any of these apply?"
        case .about: "About you"
        case .activity: "Day to day"
        case .result: "Your number"
        }
    }

    private var note: String? {
        switch step {
        case .goal: "Change it any time."
        case .health: "If one does, your doctor's number beats ours."
        case .about: "Your daily burn depends on these. They stay on this phone."
        case .activity: "Most people are the first one. Pick the lowest that fits."
        case .result: nil
        }
    }

    private var answered: Bool {
        switch step {
        case .goal: answers.goal != nil
        case .health: answers.health != nil
        case .about: answers.sex != nil && !answers.born.isEmpty && !answers.weight.isEmpty && (!answers.height.isEmpty || !answers.feet.isEmpty)
        case .activity: answers.activity != nil
        case .result: true
        }
    }

    private func next() {
        problem = step == .about ? answers.problem(today: app.today) : nil
        guard problem == nil else {
            return
        }
        if step == .goal && answers.goal == .track {
            // Nothing to work out, so nothing to ask.
            app.sheet = nil
            app.justTrack()
            return
        }
        step = Step(rawValue: step.rawValue + 1) ?? .result
    }
}

/// What has been answered so far, as typed.
struct BodyAnswers {
    var goal: FoodGoal?
    var pace: FoodPace?
    /// True when something applies and no number may be suggested.
    var health: Bool?
    var sex: Sex?
    var born = ""
    var height = ""
    var feet = ""
    var inches = ""
    var weight = ""
    var activity: Int?
    private var unit = WeightUnit.kg
    /// The stored weight and height, and what they read as, so opening and saving changes nothing.
    private var saved: (weight: String, kg: Double, height: [String], cm: Double)?

    init() {}

    init(_ body: BodyProfile?, weighed: Double?, unit: WeightUnit) {
        self.unit = unit
        if let kg = body?.weightKg ?? weighed {
            weight = BodyWords.text(kg, unit)
        }
        guard let body else {
            return
        }
        goal = body.goal
        pace = body.pace
        health = body.noAutoTarget
        sex = body.sex
        born = String(body.birthYear)
        activity = body.activity
        height = Copy.number(body.heightCm)
        let total = Int((body.heightCm / 2.54).rounded())
        feet = String(total / 12)
        inches = String(total % 12)
        saved = (weight, body.weightKg, [height, feet, inches], body.heightCm)
    }

    var weightKg: Double? {
        if let saved, saved.weight == weight {
            return saved.kg
        }
        return Copy.parse(weight).map { EnteredWeight(body: $0, unit: unit).kg }
    }

    var heightCm: Double? {
        if let saved, saved.height == [height, feet, inches] {
            return saved.cm
        }
        if unit == .kg {
            return Copy.parse(height)
        }
        guard let feet = Int(feet), feet < 10, let extra = inches.isEmpty ? 0 : Int(inches), (0..<12).contains(extra) else {
            return nil
        }
        let total = feet * 12 + extra
        return (Double(total) * 2.54 * 10).rounded() / 10
    }

    /// Everything needed for the maths; nil until it is all there.
    var body: BodyProfile? {
        guard let goal, let sex, let year = Int(born), let heightCm, let weightKg, let activity else {
            return nil
        }
        return BodyProfile(
            sex: sex, birthYear: year, heightCm: heightCm, weightKg: weightKg, activity: activity,
            goal: goal, pace: pace, noAutoTarget: health ?? false
        )
    }

    /// What is wrong with the typed numbers, in words.
    func problem(today: LocalDay) -> String? {
        let year = today.ymd.year
        guard let born = Int(born), (year - 120...year).contains(born) else {
            return "Your birth year should be between \(year - 120) and \(year)."
        }
        if unit == .lb, let extra = Int(inches), extra > 11 {
            return "Inches go up to 11. After that it is one more foot."
        }
        guard let heightCm, (100.0...250).contains(heightCm) else {
            return unit == .kg ? "Your height should be between 100 and 250 cm." : "Your height should be between 3 ft 4 in and 8 ft 2 in."
        }
        guard let weightKg, (25.0...350).contains(weightKg) else {
            return unit == .kg ? "Your weight should be between 25 and 350 kg." : "Your weight should be between 56 and 771 lb."
        }
        return nil
    }
}

private struct HealthQuestion: View {
    @Binding var answers: BodyAnswers
    @State private var picked: Set<String> = []
    @Environment(\.palette) private var palette

    private static let options = [
        "Pregnant or breastfeeding", "Kidney disease", "Insulin or diabetes tablets", "Eating disorder, now or before", "A doctor or dietitian set my diet",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Self.options, id: \.self) { option in
                Chip(option, selected: picked.contains(option), checkmark: true) {
                    if picked.remove(option) == nil {
                        picked.insert(option)
                    }
                    answers.health = picked.isEmpty ? nil : true
                }
            }
            if answers.health == true && picked.isEmpty {
                // Which one it was is never kept, only that there was one.
                Chip("One of these applies", selected: true, checkmark: true) {
                    answers.health = nil
                }
            }
            Chip("None of these", selected: answers.health == false, checkmark: true) {
                picked = []
                answers.health = false
            }
            .accessibilityIdentifier("health-none")
            Text("This only decides whether Tempo suggests a number. Which one you picked is not saved.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 8)
        }
    }
}

private struct AboutQuestion: View {
    @Binding var answers: BodyAnswers
    let unit: WeightUnit
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TField("Birth year", text: $answers.born, keyboard: .numberPad, unit: "born")
                .accessibilityIdentifier("born")
            if unit == .kg {
                TField("Height", text: $answers.height, keyboard: .decimalPad, unit: "cm")
                    .accessibilityIdentifier("height")
            } else {
                HStack(spacing: 10) {
                    TField("Height", text: $answers.feet, keyboard: .numberPad, unit: "ft")
                        .accessibilityIdentifier("height")
                    TField("Inches", text: $answers.inches, keyboard: .numberPad, unit: "in")
                        .accessibilityIdentifier("inches")
                }
            }
            TField("Weight", text: $answers.weight, keyboard: .decimalPad, unit: unit.rawValue)
                .accessibilityIdentifier("body-weight")
            FieldLabel("Which formula fits?")
            ChipFlow(options: [(Sex.female, "Female"), (.male, "Male"), (.average, "Average")]) { value in
                answers.sex == value
            } pick: { value in
                answers.sex = value
            }
            Text("Daily burn is worked out a little differently for each. Average is the middle of both.")
                .type(.small)
                .foregroundStyle(palette.muted)
        }
    }
}

/// The number and its pace, or why there is none.
private struct BodyResult: View {
    let profile: BodyProfile
    @Binding var answers: BodyAnswers
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var typed = ""

    var body: some View {
        // While a doctor's number is in force nothing is suggested over it, whatever the answers say.
        if let options = try? Targets.options(profile, today: app.today, clinicianTarget: app.app.food.target?.setByClinician ?? false) {
            switch options.none {
            case .underNineteen:
                words("Tempo does not suggest numbers under 19. You can still log everything.")
                justTrack(.accent)
            case .noAutoTarget:
                clinician
            case .justTrack, nil:
                if profile.goal == .lose && options.defaultLosePace == nil {
                    notAdvised
                } else {
                    suggested(options)
                }
            }
        } else {
            words("That did not work out. Go back and check your answers.")
        }
    }

    private func words(_ text: String) -> some View {
        Text(text)
            .type(.body)
            .foregroundStyle(palette.text2)
    }

    private func justTrack(_ kind: TButton.Kind) -> some View {
        TButton("Just track", kind: kind, fill: true) {
            app.sheet = nil
            app.justTrack(body: profile)
        }
        .accessibilityIdentifier("body-track")
        .padding(.top, kind == .accent ? 26 : 10)
    }

    @ViewBuilder private var clinician: some View {
        let kcal = Int(typed)
        words("Tempo will not suggest one for you. If a doctor or dietitian gave you a number, put it here.")
        TField(app.app.food.target.map { String($0.kcal) } ?? "2000", text: $typed, keyboard: .numberPad, unit: "kcal a day")
            .accessibilityIdentifier("clinician-kcal")
            .padding(.top, 18)
            .onChange(of: typed) {
                typed = String(KcalText.clean(typed).prefix(4))
            }
        TButton("Save it, they set it", fill: true) {
            if let kcal {
                app.sheet = nil
                app.saveTarget(kcal, byClinician: true, body: profile)
            }
        }
        .disabled(!(kcal.map(Targets.manualRange.contains) ?? false))
        .padding(.top, 20)
        justTrack(.ghost)
    }

    @ViewBuilder private var notAdvised: some View {
        words("At your weight, eating less is not advised. Pick another way in.")
        TButton("Keep my weight", kind: .soft, fill: true) {
            answers.goal = .keep
            answers.pace = nil
        }
        .padding(.top, 22)
        TButton("Gain weight", kind: .soft, fill: true) {
            answers.goal = .gain
            answers.pace = nil
        }
        .padding(.top, 10)
        justTrack(.ghost)
    }

    @ViewBuilder private func suggested(_ options: TargetOptions) -> some View {
        let pace = try? Targets.resolvePace(goal: profile.goal, pace: profile.pace, options: options)
        let paces = options.options.filter { $0.goal == profile.goal && $0.pace != nil }
        if let option = options.suggestion(goal: profile.goal, pace: pace ?? nil) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Copy.grouped(option.targetKcal))
                    .type(.hero)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("kcal a day")
                    .type(.body)
                    .foregroundStyle(palette.text2)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("suggested")
            if paces.count > 1 {
                ChipFlow(options: paces.map { ($0.pace, Self.name($0.pace)) }) { value in
                    value == option.pace
                } pick: { value in
                    answers.pace = value
                }
                .padding(.top, 20)
            }
            words(explain(option))
                .padding(.top, 20)
            TButton("Use this number", fill: true) {
                var saved = profile
                saved.pace = option.pace
                app.sheet = nil
                app.saveTarget(option.targetKcal, byClinician: false, body: saved)
            }
            .accessibilityIdentifier("use-number")
            .padding(.top, 24)
            TButton("I'll set my own", kind: .ghost, fill: true) {
                var answered = profile
                answered.pace = option.pace
                let saved = answered
                let turn = app.sheetTurn
                Task {
                    if await app.change({ try await $0.saveBody(saved, now: Date()) }).value, app.sheetTurn == turn {
                        app.sheet = .foodTarget
                    }
                }
            }
            .padding(.top, 10)
        }
    }

    private func explain(_ option: TargetOption) -> String {
        guard let kg = option.kgPerWeek else {
            return "An estimate. Most people's real number is within a couple of hundred of it, and logging shows yours."
        }
        let pace = FoodTargets.pace(kg, app.unit)
        if option.floorApplied {
            return "This is the lowest Tempo suggests, so it goes more slowly, \(pace)."
        }
        return "That is \(pace). It is an estimate, and logging shows your real number."
    }

    private static func name(_ pace: FoodPace?) -> String {
        switch pace {
        case .gentle: "Gentle"
        case .steady: "Steady"
        case .faster: "Faster"
        case .lean: "Lean"
        case nil: ""
        }
    }
}
