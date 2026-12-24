import SwiftUI
import TempoCore

/// Welcome, then three short steps. Nothing is saved until the last one.
struct FirstRun: View {
    @Environment(AppModel.self) private var app
    @Environment(\.calm) private var calm
    @State private var step = 0
    @State private var answers = FirstAnswers()
    @State private var saving = false

    var body: some View {
        ZStack {
            if step == 0 {
                Welcome {
                    go(to: 1)
                }
                .transition(.opacity)
            } else {
                Page(bottom: 40) {
                    StepDots(step: step)
                    pane
                        .id(step)
                        .transition(.opacity)
                    HStack {
                        LinkButton("Back") {
                            go(to: step - 1)
                        }
                        Spacer()
                        TButton(step == 3 ? "Start" : "Continue", icon: "arrow") {
                            next()
                        }
                        .disabled(saving || (step == 1 && answers.cleanName.isEmpty))
                    }
                    .padding(.top, 36)
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            answers.theme = app.palette.id
        }
    }

    @ViewBuilder private var pane: some View {
        switch step {
        case 1:
            AboutStep(answers: $answers)
        case 2:
            GoalStep(answers: $answers)
        default:
            ThemeStep(answers: $answers)
        }
    }

    private func go(to next: Int) {
        withAnimation(Motion.pick(Motion.slow, calm: calm)) {
            step = next
        }
    }

    private func next() {
        if step < 3 {
            go(to: step + 1)
            return
        }
        guard let store = app.store else {
            return
        }
        saving = true
        let person = answers.person(id: store.newId(now: Date()))
        Task {
            await app.finishFirstRun(person, weekGoal: answers.days)
            saving = false
        }
    }
}

/// What the three steps ask.
struct FirstAnswers {
    var name = ""
    var pronouns: String?
    var figures = "mixed"
    var goal = TrainingGoal.stronger
    var kit = ["Full gym"]
    var days = 3
    var theme = "sunset"

    var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    func person(id: String) -> Person {
        Person(
            id: id, displayName: String(cleanName.prefix(40)), pronouns: pronouns, figures: figures, avatar: Figures.avatar(pronouns: pronouns),
            trainGoal: goal.rawValue, kit: kit, unit: Locale.current.measurementSystem == .us ? .lb : .kg, theme: theme
        )
    }
}

enum TrainingGoal: String, CaseIterable {
    case stronger, well, skill, back

    var title: String {
        switch self {
        case .stronger:
            return "Get stronger"
        case .well:
            return "Move better and feel well"
        case .skill:
            return "Learn a skill"
        case .back:
            return "Get back into it"
        }
    }

    var icon: String {
        switch self {
        case .stronger:
            return "target"
        case .well:
            return "heart"
        case .skill:
            return "compass"
        case .back:
            return "sparkle"
        }
    }
}

/// Where a person trains. The order is the order on screen.
enum Kit {
    static let all = ["Full gym", "Home dumbbells", "Bands", "Seated setup", "No equipment"]
    static let pronouns = ["She/her", "He/him", "They/them"]

    /// "picked for a full gym"
    static func phrase(_ kit: [String]) -> String {
        let words = kit.compactMap { name -> String? in
            switch name {
            case "Full gym":
                return "a full gym"
            case "Home dumbbells":
                return "home dumbbells"
            case "Bands":
                return "bands"
            case "Seated setup":
                return "a seated setup"
            case "No equipment":
                return "no equipment"
            default:
                return nil
            }
        }
        return words.isEmpty ? "a full gym" : Copy.list(words)
    }

    /// Picks one more or one less, and never leaves the list empty.
    static func toggled(_ name: String, in kit: [String]) -> [String] {
        if kit.contains(name) {
            return kit.count == 1 ? kit : kit.filter { $0 != name }
        }
        return all.filter { kit.contains($0) || $0 == name }
    }
}

private struct Welcome: View {
    let start: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            Icon("logo", size: 26)
                            Text("Tempo")
                                .font(.custom(FontName.displayBold, size: 20, relativeTo: .title3))
                        }
                        Spacer(minLength: 220)
                        Heading("Train like yourself.", .welcome)
                            // Any larger and "yourself" breaks in the middle of the word.
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                            .accessibilityAddTraits(.isHeader)
                            .rise(1)
                        Text("An illustrated gym log for everyone in the house.")
                            .font(.custom(FontName.sansMedium, size: 16, relativeTo: .body))
                            .frame(maxWidth: 290, alignment: .leading)
                            .padding(.top, 14)
                            .rise(2)
                        TButton("Get started", icon: "arrow", kind: .onField, action: start)
                            .padding(.top, 28)
                            .rise(3)
                    }
                    .foregroundStyle(palette.onAccent)
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, top + 16)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity, minHeight: max(548, proxy.size.height + top - 74), alignment: .topLeading)
                    .background(alignment: .topTrailing) {
                        if typeSize < .accessibility1 {
                            Art(name: "squat_woman", onAccent: true)
                                .frame(height: 520)
                                .offset(x: 96, y: top + 10)
                        }
                    }
                    .background(palette.accent)
                    .clipShape(.rect(bottomLeadingRadius: Metrics.radiusCard, bottomTrailingRadius: Metrics.radiusCard))
                    Text("Your training stays private on this phone.")
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.horizontal, Metrics.gutter)
                }
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectHidden(true, for: .top)
            .ignoresSafeArea(edges: .top)
        }
        .background(palette.bg)
    }
}

/// Three bars that fill as the steps go by.
private struct StepDots: View {
    let step: Int
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? palette.accent : palette.surface2)
                    .frame(height: 4)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 34)
        .accessibilityElement()
        .accessibilityLabel("Step \(step) of 3")
    }
}

private struct AboutStep: View {
    @Binding var answers: FirstAnswers

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading("What should we call you?", .poster)
                .accessibilityAddTraits(.isHeader)
            FieldLabel("Name")
            TField("Your name", text: $answers.name)
                .textContentType(.givenName)
                .submitLabel(.done)
                .accessibilityIdentifier("name")
            FieldLabel("Pronouns")
            ChipFlow(options: Kit.pronouns.map { ($0, $0) } + [("", "Just my name")]) { value in
                (answers.pronouns ?? "") == value
            } pick: { value in
                answers.pronouns = value.isEmpty ? nil : value
            }
            FieldLabel("Figures in the app")
            ChipFlow(options: [("like-me", "Like me"), ("mixed", "Everyone mixed")]) { value in
                answers.figures == value
            } pick: { value in
                answers.figures = value
            }
        }
    }
}

private struct GoalStep: View {
    @Binding var answers: FirstAnswers

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading("What are you training for?", .poster)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 20)
            GoalChoice(goal: $answers.goal)
            FieldLabel("Where do you train?")
            ChipFlow(options: Kit.all.map { ($0, $0) }) { value in
                answers.kit.contains(value)
            } pick: { value in
                answers.kit = Kit.toggled(value, in: answers.kit)
            }
            FieldLabel("Days a week")
            DaysPicker(days: $answers.days)
        }
    }
}

/// The four goals as rows, one picked.
struct GoalChoice: View {
    @Binding var goal: TrainingGoal

    var body: some View {
        ChoiceRows(options: TrainingGoal.allCases.map { .init(value: $0, icon: $0.icon, title: $0.title) }, picked: goal) { option in
            goal = option
        }
    }
}

private struct ThemeStep: View {
    @Binding var answers: FirstAnswers
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let starter = Picks.starterPlan(goal: answers.goal.rawValue, kit: answers.kit, in: app.catalogue)
        let minutes = starter.items.reduce(0) { $0 + SessionPlan.minutes(sets: $1.sets, hold: app.catalogue[$1.slug]?.hold ?? false) }
        VStack(alignment: .leading, spacing: 0) {
            Heading("Make it yours.", .poster)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 20)
            ThemePicker(selected: Binding {
                answers.theme
            } set: { theme in
                answers.theme = theme
                app.apply(theme: theme)
            })
            FieldCard {
                VStack(alignment: .leading, spacing: 10) {
                    Heading("Start here", .poster)
                        .frame(maxWidth: 150, alignment: .leading)
                    Text("\(starter.name).\n\(Copy.count(starter.items.count, "exercise")), about \(Copy.minutes(minutes)).")
                        .font(.custom(FontName.sansMedium, size: 14, relativeTo: .subheadline))
                }
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: 260, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    if typeSize < .accessibility1 {
                        Art(name: "squat_woman", onAccent: true)
                            .frame(height: 290)
                            .offset(x: 34, y: 24)
                    }
                }
            }
            .padding(.top, 24)
            .accessibilityElement(children: .combine)
        }
    }
}
