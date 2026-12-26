import SwiftUI
import TempoCore

/// Type a weight or a number of reps instead of stepping to it.
struct NumberSheet: View {
    let at: SetPosition
    let field: SetField
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var text = ""
    @State private var problem: String?

    var body: some View {
        let move = app.workout.flatMap { app.catalogue[$0.open.blocks[safe: at.block]?.exercise ?? ""] }
        SheetBody(field == .weight ? "Weight" : (move?.hold == true ? "Seconds" : "Reps"), note: "\(move?.name ?? "Set"), set \(at.set + 1)") {
            TField(
                current, text: $text, keyboard: field == .weight ? .decimalPad : .numberPad,
                unit: field == .weight ? app.unit.rawValue : (move?.hold == true ? "s" : "reps"), autofocus: true
            )
            .accessibilityIdentifier("number")
            .padding(.top, 20)
            if let problem {
                Text(problem)
                    .type(.small)
                    .foregroundStyle(palette.danger)
                    .padding(.top, 10)
            }
            TButton("Set it", fill: true) {
                save(hold: move?.hold ?? false)
            }
            .disabled(Copy.parse(text) == nil)
            .padding(.top, 16)
        }
        .onChange(of: text) {
            problem = nil
        }
    }

    private var current: String {
        guard let set = app.workout?.set(at) else {
            return ""
        }
        return field == .weight ? app.unit.text(set.weightKg) : "\(set.reps)"
    }

    private func save(hold: Bool) {
        guard let value = Copy.parse(text), let workout = app.workout else {
            return
        }
        problem = Self.problem(value, field: field, hold: hold, unit: app.unit)
        guard problem == nil else {
            return
        }
        if field == .weight {
            workout.setWeight(at, typed: value)
        } else {
            workout.setReps(at, Int(value))
        }
        app.sheet = nil
    }

    /// Why a typed number cannot be used, in the words quick entry uses for the same thing.
    static func problem(_ value: Double, field: SetField, hold: Bool, unit: WeightUnit, most: (reps: Int, seconds: Int) = (100, 300)) -> String? {
        if field == .weight {
            return value > unit.maxTyped ? "Weights go up to \(Copy.number(unit.maxTyped)) \(unit.rawValue)." : nil
        }
        if value < 1 {
            return hold ? "Each hold needs at least 1 second." : "Each set needs at least 1 rep."
        }
        if hold {
            return value > Double(most.seconds) ? "Holds go up to \(most.seconds) seconds." : nil
        }
        return value > Double(most.reps) ? "Reps go up to \(most.reps) a set." : nil
    }
}

/// All sets of a move in one line of text, for people who log after the fact.
struct ShorthandSheet: View {
    let block: Int
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var text = ""
    @State private var problem: String?

    var body: some View {
        let slug = app.workout?.open.blocks[safe: block]?.exercise ?? ""
        let move = app.catalogue[slug]
        let hold = move?.hold ?? false
        let weighted = (move?.baseKg ?? 0) > 0
        let read = Shorthand.parse(text, weighted: weighted, hold: hold, maxWeight: app.unit.maxTyped)
        SheetBody("Type your sets", note: hold
            ? "Seconds for each set, with a dash between them."
            : "\(weighted ? "Weight, then reps" : "Reps"). A dash starts the next set. Add @8 for how hard it was.") {
            TField(hold ? "45-40-40" : (weighted ? "60 3x5   or   22.5 8-8-7 @8" : "6-5-5   or   3x10 @8"), text: $text, autofocus: true)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.top, 20)
            if let problem {
                Text(problem)
                    .type(.small)
                    .foregroundStyle(palette.danger)
                    .padding(.top, 10)
            } else if case .success(let sets) = read {
                Text(preview(sets, move: move))
                    .type(.small)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 10)
            }
            TButton(button(read), fill: true) {
                switch read {
                case .success(let sets):
                    app.workout?.log(sets, block: block)
                    app.sheet = nil
                case .failure(let error):
                    problem = words(error)
                }
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            .padding(.top, 16)
        }
        .onChange(of: text) {
            problem = nil
        }
    }

    /// The typed weight is in the person's own unit, so it is shown as typed.
    private func preview(_ sets: [SetFact], move: Move?) -> String {
        sets.map { SetWords(move: move, unit: .kg).one($0) }.joined(separator: ", ")
    }

    private func button(_ read: Result<[SetFact], ShorthandError>) -> String {
        if case .success(let sets) = read {
            return "Log \(Copy.count(sets.count, "set"))"
        }
        return "Log sets"
    }

    private func words(_ error: ShorthandError) -> String {
        switch error {
        case .badInput:
            return "Could not read that. Try 60 3x5 or 22.5 8-8-7."
        case .needWeight:
            return "Add a weight first, like 60 8-8-7."
        case .tooMany:
            return "You can log up to 20 sets at once."
        case .repsTooHigh:
            return "Reps go up to 100 a set."
        case .repsTooLow:
            return "Each set needs at least 1 rep."
        case .holdTooHigh:
            return "Holds go up to 300 seconds."
        case .holdTooLow:
            return "Each hold needs at least 1 second."
        case .weightTooHigh:
            return "Weights go up to \(Copy.number(app.unit.maxTyped)) \(app.unit.rawValue)."
        case .rpeOutOfRange:
            return "How hard it was goes from 1 to 10, like @8."
        }
    }
}

struct FinishSheet: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let progress = app.workout?.open.progress ?? WorkoutProgress(done: 0, total: 0)
        let left = progress.total - progress.done
        SheetBody("Finish with \(progress.done) of \(progress.total) sets?", note: left == 1 ? "The open set is not saved." : "The \(left) open sets are not saved.") {
            TButton("Finish now", fill: true) {
                app.sheet = nil
                Task {
                    await app.workout?.finish()
                }
            }
            .accessibilityIdentifier("finish-now")
            .padding(.top, 24)
            TButton("Keep going", kind: .soft, fill: true) {
                app.sheet = nil
            }
            .padding(.top, 10)
        }
    }
}

struct LeaveSheet: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let ticked = (app.workout?.open.progress.done ?? 0) > 0
        SheetBody("Leave this workout?", note: "It can wait for you on Home, with \(ticked ? "every set you ticked" : "the changes you made").") {
            TButton("Keep it for later", fill: true) {
                app.sheet = nil
                app.train = nil
            }
            .padding(.top, 24)
            TButton("Keep going", kind: .soft, fill: true) {
                app.sheet = nil
            }
            .padding(.top, 10)
            TButton("Delete this workout", kind: .danger, fill: true) {
                app.sheet = nil
                Task {
                    await app.workout?.leave()
                }
            }
            .padding(.top, 10)
        }
    }
}

/// Close stand-ins for one move of the live session.
struct SwapSheet: View {
    let block: Int
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let slug = app.workout?.open.blocks[safe: block]?.exercise ?? ""
        let name = app.catalogue[slug]?.name ?? "this exercise"
        let options = Picks.swaps(
            for: slug, kit: app.person?.kit ?? [], exclude: app.workout?.open.slugs ?? [], area: app.app.hurt?.area, in: app.catalogue
        )
        SheetBody("Swap \(name.lowercasedFirst)", note: "Same muscles, with what you have.") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(options, id: \.self) { option in
                    if let move = app.catalogue[option] {
                        Button {
                            let turn = app.sheetTurn
                            Task {
                                if await app.workout?.swap(block: block, to: option) == true {
                                    app.closeSheet(ifStill: turn)
                                    app.show(Toast(icon: "swap", title: "Swapped to \(move.name.lowercasedFirst)"))
                                }
                            }
                        } label: {
                            Row(tile: .thumb(option), title: move.name, note: last(move))
                        }
                        .buttonStyle(.press)
                    }
                }
                if options.isEmpty {
                    Text("Nothing else fits your kit for this muscle.")
                        .type(.body)
                        .foregroundStyle(palette.text2)
                }
                LinkButton("Look through the whole library") {
                    app.sheet = .addMove(replacing: block)
                }
            }
            .padding(.top, 20)
        }
    }

    private func last(_ move: Move) -> String {
        guard let sets = app.app.lifts[move.slug]?.lastSets, let top = SetWords.top(sets, assisted: move.assisted) else {
            return MoveWords.line(move)
        }
        return "Last time \(SetWords(move: move, unit: app.unit).one(top))"
    }
}

/// Weight step and rest time for one move, from now on.
struct MovePrefsSheet: View {
    let slug: String
    @Environment(AppModel.self) private var app
    @State private var pref = MovePref()

    var body: some View {
        if let move = app.catalogue[slug] {
            let step = Defaults.weightStepKg(move.traits, override: pref.weightStepKg)
            let rest = Defaults.restSeconds(move.traits, override: pref.restSeconds)
            SheetBody(move.name, note: "These apply every time you do this move.") {
                if let machine = pref.machine {
                    FieldLabel("Weights on the machine")
                    Text(machine.line)
                        .type(.body)
                    LinkButton("Change") {
                        app.sheet = .machine(slug)
                    }
                } else if !move.hold {
                    FieldLabel("Weight step")
                    ChipFlow(options: options.map { ($0, "\(label($0)) \(app.unit.rawValue)") }) { value in
                        abs(value - step) < 0.01
                    } pick: { value in
                        pref.weightStepKg = value
                    }
                }
                FieldLabel("Rest after each set")
                StepCell(value: Copy.clock(rest), unit: "min:sec", label: "Rest after each set", canMinus: rest > 30, canPlus: rest < 300) {
                    pref.restSeconds = max(30, rest - 15)
                } plus: {
                    pref.restSeconds = min(300, rest + 15)
                } edit: {}
                TButton("Save", fill: true) {
                    save()
                }
                .padding(.top, 24)
                if pref != MovePref(machine: pref.machine) {
                    TButton("Use the defaults", kind: .soft, fill: true) {
                        pref = MovePref(machine: pref.machine)
                        save()
                    }
                    .padding(.top, 10)
                }
            }
            .onAppear {
                pref = app.app.prefs[slug] ?? MovePref()
            }
        }
    }

    private var options: [Double] {
        app.unit == .kg ? [0.5, 1, 1.25, 2, 2.5, 4, 5, 10] : [2.5, 5, 10].map { $0 * 0.45359237 }
    }

    private func label(_ kg: Double) -> String {
        Copy.number(app.unit == .kg ? kg : (app.unit.amount(kg) * 2).rounded() / 2)
    }

    private func save() {
        let saved = pref
        app.updatePref(slug) {
            $0.weightStepKg = saved.weightStepKg
            $0.restSeconds = saved.restSeconds
        }
        app.sheet = nil
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension String {
    /// "Pushups" inside a sentence: "pushups". "TRX row" and "Barbell Bench Press" stay as they are.
    var lowercasedFirst: String {
        guard let first, first.isUppercase, !dropFirst().contains(where: \.isUppercase) else {
            return self
        }
        return first.lowercased() + dropFirst()
    }
}
