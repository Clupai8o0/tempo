import SwiftUI
import TempoCore

/// Builds or changes one plan. Targets are optional: a plan can be just names.
struct PlanScreen: View {
    let planId: String?
    let weekday: Int?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Page(bottom: 40) {
            HStack {
                IconButton("back", label: "Back") {
                    app.back()
                }
                Spacer()
                TButton("Save", small: true) {
                    app.back()
                }
                .disabled(app.draft?.plan.items.isEmpty ?? true)
                .accessibilityIdentifier("save-plan")
            }
            .padding(.bottom, 22)
            if let draft = app.draft {
                PlanEditor(draft: draft)
            }
        }
        .background(palette.bg)
        .onAppear {
            app.openDraft(planId: planId, weekday: weekday)
        }
        .onDisappear {
            app.closeDraft()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                app.keepDraft()
            }
        }
    }
}

private struct PlanEditor: View {
    @Bindable var draft: PlanDraft
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        Heading(title, .hero)
            .accessibilityAddTraits(.isHeader)
        FieldLabel("Plan name")
        TField(draft.days.min().map(Copy.weekday) ?? "Upper A", text: $draft.plan.name)
            .submitLabel(.done)
            .accessibilityIdentifier("plan-name")
        VStack(alignment: .leading, spacing: 22) {
            ForEach(draft.plan.items) { line in
                PlanRow(line: line)
            }
        }
        .padding(.top, draft.plan.items.isEmpty ? 0 : 28)
        TButton("Add exercise", icon: "plus", kind: draft.plan.items.isEmpty ? .accent : .ghost, fill: true) {
            app.sheet = .addMove()
        }
        .accessibilityIdentifier("add-exercise")
        .padding(.top, 28)
        FieldLabel("Days")
        ChipFlow(options: (1...7).map { ($0, String(Copy.weekday($0).prefix(3))) }) { day in
            draft.days.contains(day)
        } pick: { day in
            draft.days.formSymmetricDifference([day])
        }
        if let taken {
            Text(taken)
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 12)
        }
        if draft.original != nil {
            TButton("Delete plan", kind: .danger, fill: true) {
                app.deletePlan(draft)
                app.back()
            }
            .padding(.top, 36)
        }
    }

    private var title: String {
        if draft.days.count == 1, let day = draft.days.first {
            return Copy.weekday(day)
        }
        return draft.original == nil ? "New plan" : "Your plan"
    }

    /// Says which plan a chosen day is taken from.
    private var taken: String? {
        let lost = draft.days.sorted().compactMap { day -> String? in
            guard let id = draft.week[day], id != draft.plan.id, let plan = app.app.plans.first(where: { $0.id == id }) else {
                return nil
            }
            return "\(plan.name) on \(Copy.weekday(day))"
        }
        return lost.isEmpty ? nil : "This takes the place of \(Copy.list(lost))."
    }
}

private struct PlanRow: View {
    let line: PlanLine
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let move = app.catalogue[line.exercise]
        Button {
            app.sheet = .planLine(line)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Thumb(slug: line.exercise)
                    .padding(4)
                    .frame(width: 48, height: 48)
                    .background(palette.surface2, in: .rect(cornerRadius: Metrics.radiusSmall))
                VStack(alignment: .leading, spacing: 8) {
                    Text(move?.name ?? line.exercise)
                        .type(.bodyStrong)
                        .multilineTextAlignment(.leading)
                    FlowLayout(spacing: 6) {
                        ForEach(tags(move), id: \.self) { tag in
                            Text(tag)
                                .type(.smallStrong)
                                .foregroundStyle(palette.text2)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .background(palette.surface2, in: .capsule)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Changes sets, reps and weight")
    }

    private func tags(_ move: Move?) -> [String] {
        guard let reps = line.reps else {
            return [Copy.count(line.sets, "set"), "Follows last time"]
        }
        let size = "\(line.sets) x \(reps)\(move?.hold == true ? " s" : "")"
        guard let kg = line.weightKg, kg > 0 else {
            return [size]
        }
        return [size, app.unit.full(kg)]
    }
}

/// Sets, reps and weight for one line, with last time next to them so plans stay honest.
struct PlanLineSheet: View {
    @State private var line: PlanLine
    @State private var fixed: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    init(line: PlanLine) {
        _line = State(initialValue: line)
        _fixed = State(initialValue: line.reps != nil)
    }

    var body: some View {
        if let move = app.catalogue[line.exercise] {
            SheetBody(move.name) {
                ChipFlow(options: [(false, "Follow last time"), (true, "Set it myself")]) { value in
                    fixed == value
                } pick: { value in
                    fixed = value
                    if value {
                        start(move)
                    }
                }
                .padding(.top, 20)
                let layout = typeSize < .accessibility1 && fixed
                    ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 10))
                layout {
                    StepCell(value: "\(line.sets)", unit: line.sets == 1 ? "set" : "sets", label: "Sets", canMinus: line.sets > 1, canPlus: line.sets < 8) {
                        line.sets -= 1
                    } plus: {
                        line.sets += 1
                    } edit: {}
                    if fixed {
                        amounts(move)
                    }
                }
                .padding(.top, 20)
                Text(history(move))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 16)
                TButton("Save", fill: true) {
                    save()
                }
                .accessibilityIdentifier("save-line")
                .padding(.top, 24)
                order
            }
        } else {
            SheetBody("Not in the library", note: "This exercise is no longer there, so it is left out of your sessions.") {
                order
            }
        }
    }

    @ViewBuilder private func amounts(_ move: Move) -> some View {
        let reps = line.reps ?? move.reps
        let step = move.hold ? 5 : 1
        let range = move.hold ? 5...300 : 1...30
        StepCell(
            value: "\(reps)", unit: move.hold ? "s" : "reps", label: move.hold ? "Seconds" : "Reps",
            canMinus: reps > range.lowerBound, canPlus: reps < range.upperBound
        ) {
            line.reps = max(range.lowerBound, reps - step)
        } plus: {
            line.reps = min(range.upperBound, reps + step)
        } edit: {}
        if move.baseKg > 0 {
            let kg = line.weightKg ?? 0
            StepCell(value: app.unit.text(kg), unit: app.unit.rawValue, label: "Weight", canMinus: kg > 0, canPlus: kg < 500) {
                nudge(move, -1)
            } plus: {
                nudge(move, 1)
            } edit: {}
        }
    }

    @ViewBuilder private var order: some View {
        if let items = app.draft?.plan.items, let index = items.firstIndex(where: { $0.id == line.id }) {
            SideBySide(spacing: 8) {
                TButton("Move up", kind: .soft, small: true, fill: true) {
                    save()
                    app.draft?.move(line, by: -1)
                }
                .disabled(index == 0)
                TButton("Move down", kind: .soft, small: true, fill: true) {
                    save()
                    app.draft?.move(line, by: 1)
                }
                .disabled(index == items.count - 1)
            }
            .padding(.top, 10)
            TButton("Remove from this plan", kind: .danger, fill: true) {
                app.draft?.remove(line)
                app.sheet = nil
            }
            .padding(.top, 10)
        }
    }

    /// Fixed numbers start from what the next session would use anyway.
    private func start(_ move: Move) {
        guard line.reps == nil else {
            return
        }
        let next = app.app.prefill(line, move: move, on: app.today).first
        line.reps = next?.reps ?? move.reps
        if move.baseKg > 0 {
            line.weightKg = next?.weightKg ?? move.baseKg
            line.entered = EnteredWeight(value: app.unit.fromKg(line.weightKg ?? 0), unit: app.unit)
        }
    }

    private func nudge(_ move: Move, _ direction: Int) {
        if let machine = app.app.prefs[move.slug]?.machine {
            if let next = machine.stepped(fromKg: line.weightKg ?? 0, by: direction) {
                line.weightKg = next.kg
                line.entered = next.entered
            }
            return
        }
        let stepKg = Defaults.weightStepKg(move.traits, override: app.app.prefs[move.slug]?.stepKg)
        let typed = app.unit.fromKg(line.weightKg ?? 0) + Double(direction) * app.unit.step(fromKg: stepKg)
        let entered = EnteredWeight(value: min(max(typed, 0), app.unit.fromKg(500)), unit: app.unit)
        line.entered = entered
        line.weightKg = entered.kg
    }

    private func history(_ move: Move) -> String {
        let words = SetWords(move: move, unit: app.unit)
        guard let lift = app.app.lifts[move.slug], let top = SetWords.top(lift.lastSets, assisted: move.assisted) else {
            return fixed ? "You have not logged this one yet." : "The first time starts light. After that it follows what you lift."
        }
        if !fixed, let next = app.app.prefill(PlanLine(id: line.id, exercise: line.exercise, sets: line.sets), move: move, on: app.today).first {
            return "Next time: \(words.plan(sets: line.sets, reps: next.reps, weightKg: next.weightKg)). It moves up when you hit every rep."
        }
        let best = BestWords.best(lift.record, move: move, unit: app.unit).map { " Best \($0)." } ?? ""
        return "Last time \(words.one(top)).\(best)"
    }

    private func save() {
        var saved = line
        if !fixed {
            saved.reps = nil
            saved.weightKg = nil
            saved.entered = nil
        }
        app.draft?.update(saved)
        app.sheet = nil
    }
}
