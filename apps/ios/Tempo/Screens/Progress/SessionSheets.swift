import SwiftUI
import TempoCore

/// A finished session: every set, each one tap away from being fixed.
struct SessionSheet: View {
    let session: SessionRow
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var sets: [LoggedSet] = []
    @State private var asksDelete = false

    var body: some View {
        SheetBody(session.planName ?? "Your session", note: note) {
            HStack(alignment: .top, spacing: 28) {
                Stat(name: "Sets", value: Copy.grouped(session.sets))
                if session.volumeKg > 0 {
                    Stat(name: "Volume", value: Copy.compact(app.unit.amount(session.volumeKg)), unit: app.unit.rawValue)
                }
                Stat(name: "Time", value: "\(session.minutes)", unit: "min")
            }
            .padding(.top, 22)
            VStack(alignment: .leading, spacing: 26) {
                ForEach(blocks, id: \.first?.id) { block in
                    BlockSets(sets: block)
                }
            }
            .padding(.top, 30)
            Text("Tap a set to fix it.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 24)
            TButton("Done", fill: true) {
                app.sheet = nil
            }
            .padding(.top, 20)
            TButton("Delete this session", kind: .danger, fill: true) {
                asksDelete = true
            }
            .padding(.top, 10)
        }
        .task(id: app.version) {
            sets = (try? await app.store?.session(id: session.id)) ?? []
        }
        .confirmationDialog("Delete this session?", isPresented: $asksDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let id = session.id
                app.sheet = nil
                app.change { try await $0.deleteSession(id: id, now: Date()) }
                app.show(Toast(icon: "trash", title: "Session deleted"))
            }
        } message: {
            Text("Its sets and any bests they made go too. This can't be undone.")
        }
    }

    private var note: String {
        var parts = [Copy.long(session.localDay)]
        if let feel = session.feel {
            parts.append("felt \(feel.lowercased())")
        }
        return parts.joined(separator: ", ") + (session.quiet ? ". A lighter day, records stayed quiet." : "")
    }

    /// Sets of one exercise together, in the order they were first done.
    private var blocks: [[LoggedSet]] {
        var order: [Int] = []
        var groups: [Int: [LoggedSet]] = [:]
        for set in sets {
            if groups[set.block] == nil {
                order.append(set.block)
            }
            groups[set.block, default: []].append(set)
        }
        return order.compactMap { groups[$0] }
    }
}

private struct BlockSets: View {
    let sets: [LoggedSet]
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let slug = sets.first?.exercise ?? ""
        let move = app.catalogue[slug]
        let words = SetWords(move: move, unit: app.unit)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RowTile(content: .thumb(slug))
                Text(move?.name ?? "Exercise")
                    .type(.bodyStrong)
            }
            FlowLayout(spacing: 8) {
                ForEach(sets) { set in
                    Button {
                        app.sheet = .fixSet(set)
                    } label: {
                        HStack(spacing: 6) {
                            if !set.records.isEmpty {
                                Icon("bolt", size: 16)
                                    .foregroundStyle(palette.accent)
                            }
                            Text(words.one(set.fact))
                                .font(.custom(FontName.mono, size: 15, relativeTo: .body))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: Metrics.tap)
                        .background(palette.surface2, in: .rect(cornerRadius: Metrics.radiusSmall))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("\(words.one(set.fact))\(set.records.isEmpty ? "" : ", a best")")
                    .accessibilityHint("Fixes this set")
                }
            }
        }
    }
}

/// Corrects one past set, and says what that does to the best it made before anything is saved.
struct FixSetSheet: View {
    let set: LoggedSet
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var fact: SetFact
    @State private var entered: EnteredWeight?
    @State private var history: [LiftSession] = []
    @State private var typing: SetField?
    @State private var text = ""
    @State private var problem: String?
    @State private var asksDelete = false

    init(set: LoggedSet) {
        self.set = set
        _fact = State(initialValue: set.fact)
        _entered = State(initialValue: set.entered)
    }

    private var move: Move? { app.catalogue[set.exercise] }
    private var hold: Bool { move?.hold ?? false }
    private var isOnly: Bool { app.app.sessions.last { $0.id == set.sessionId }?.sets == 1 }

    var body: some View {
        SheetBody("Fix this set", note: note) {
            if let typing {
                typed(typing)
            } else {
                steppers
                    .padding(.top, 22)
                if let warning {
                    HStack(alignment: .top, spacing: 12) {
                        Icon("bolt", size: 20)
                            .foregroundStyle(palette.accent)
                        Text(warning)
                            .type(.small)
                            .foregroundStyle(palette.text2)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.surface2, in: .rect(cornerRadius: Metrics.radius))
                    .padding(.top, 20)
                }
                TButton("Save fix", fill: true) {
                    save()
                }
                .disabled(fact == set.fact)
                .accessibilityIdentifier("save-fix")
                .padding(.top, 24)
                TButton(isOnly ? "Delete the session" : "Delete set", kind: .danger, fill: true) {
                    if isOnly {
                        asksDelete = true
                    } else {
                        remove()
                    }
                }
                .padding(.top, 10)
                .confirmationDialog("Delete the session?", isPresented: $asksDelete, titleVisibility: .visible) {
                    Button("Delete the session", role: .destructive) {
                        remove()
                    }
                } message: {
                    Text("This can't be undone.")
                }
                if isOnly {
                    Text("This is the only set of that session, so the session goes with it.")
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.top, 12)
                }
            }
        }
        .task {
            history = (try? await app.store?.lift(slug: set.exercise)) ?? []
        }
    }

    private var steppers: some View {
        HStack(alignment: .top, spacing: 12) {
            if !hold {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Weight")
                        .type(.smallStrong)
                        .foregroundStyle(palette.muted)
                    StepCell(
                        value: app.unit.text(fact.weightKg), unit: app.unit.rawValue, label: "Weight", canMinus: fact.weightKg > 0,
                        canPlus: fact.weightKg < 500
                    ) {
                        stepWeight(-1)
                    } plus: {
                        stepWeight(1)
                    } edit: {
                        text = ""
                        typing = .weight
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(hold ? "Time" : "Reps")
                    .type(.smallStrong)
                    .foregroundStyle(palette.muted)
                StepCell(value: "\(fact.reps)", unit: hold ? "seconds" : "reps", label: hold ? "Seconds" : "Reps", canMinus: fact.reps > 1, canPlus: fact.reps < 1000) {
                    fact.reps = max(1, fact.reps - (hold ? 5 : 1))
                } plus: {
                    fact.reps = min(1000, fact.reps + (hold ? 5 : 1))
                } edit: {
                    text = ""
                    typing = .reps
                }
            }
        }
        .environment(\.palette, palette.raised)
    }

    private func typed(_ field: SetField) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            TField(
                field == .weight ? app.unit.text(fact.weightKg) : "\(fact.reps)", text: $text, keyboard: field == .weight ? .decimalPad : .numberPad,
                unit: field == .weight ? app.unit.rawValue : (hold ? "s" : "reps"), autofocus: true
            )
            if let problem {
                Text(problem)
                    .type(.small)
                    .foregroundStyle(palette.danger)
            }
            TButton("Set it", fill: true) {
                guard let value = Copy.parse(text) else {
                    return
                }
                problem = NumberSheet.problem(value, field: field, hold: hold, unit: app.unit, most: (1000, 1000))
                guard problem == nil else {
                    return
                }
                if field == .weight {
                    setWeight(value)
                } else {
                    fact.reps = Int(value)
                }
                typing = nil
            }
            .disabled(Copy.parse(text) == nil)
            TButton("Cancel", kind: .ghost, fill: true) {
                problem = nil
                typing = nil
            }
        }
        .padding(.top, 20)
        .onChange(of: text) {
            problem = nil
        }
    }

    // MARK: Edits

    private func stepWeight(_ direction: Int) {
        guard let move else {
            return
        }
        if let machine = app.app.prefs[set.exercise]?.machine {
            if let next = machine.stepped(fromKg: fact.weightKg, by: direction) {
                fact.weightKg = next.kg
                entered = next.entered
            }
            return
        }
        let step = app.unit.step(fromKg: Defaults.weightStepKg(move.traits, override: app.app.prefs[set.exercise]?.stepKg))
        setWeight(app.unit.fromKg(fact.weightKg) + Double(direction) * step)
    }

    private func setWeight(_ value: Double) {
        let weight = EnteredWeight(value: min(max(value, 0), app.unit.maxTyped), unit: app.unit)
        fact.weightKg = weight.kg
        entered = app.unit == .lb ? weight : nil
    }

    private func save() {
        let (id, fact, entered) = (set.id, fact, entered)
        app.sheet = nil
        app.change { try await $0.fixSet(id: id, fact: fact, entered: entered, now: Date()) }
        app.show(Toast(title: "Set fixed"))
    }

    private func remove() {
        let id = set.id
        let title = isOnly ? "Session deleted" : "Set deleted"
        app.sheet = nil
        app.change { try await $0.deleteSet(id: id, now: Date()) }
        app.show(Toast(icon: "trash", title: title))
    }

    // MARK: Words

    private var note: String {
        let words = SetWords(move: move, unit: app.unit)
        let logged = "Logged as \(words.one(set.fact))."
        guard let session = history.first(where: { $0.id == set.sessionId }) else {
            return logged
        }
        let number = (session.sets.firstIndex { $0.id == set.id } ?? 0) + 1
        let day = session.localDay == app.today ? "Today" : Copy.listed(session.localDay, today: app.today)
        return "\(day), \(move?.name ?? "this exercise"), set \(number). \(logged)"
    }

    private var warning: String? {
        let words = SetWords(move: move, unit: app.unit)
        let effect = SetFix.effect(of: set.id, to: fact, in: history, assisted: move?.assisted ?? false)
        switch effect {
        case .becomesBest(let best):
            return "\(words.one(best)) becomes your best."
        case .fallsBack(let best):
            return "\(words.one(set.fact)) was marked as a best. Fixing it puts your best back to \(words.one(best))."
        case .clearsBest, .none:
            return nil
        }
    }
}
