import SwiftUI
import TempoCore

/// Today's session before it starts: the moves, the loads, and a shorter version when time is tight.
struct PreviewScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    /// Nil is the whole session.
    @State private var budget: Int?
    @State private var starting = false

    var body: some View {
        let session = app.day.session
        let lines = budget.map { session.fitting(minutes: $0, in: app.catalogue) }
            ?? session.lines.map { FitLine(line: $0, sets: $0.sets, kept: true) }
        let minutes = lines.filter(\.kept).reduce(0) {
            $0 + SessionPlan.minutes(sets: $1.sets, hold: app.catalogue[$1.line.exercise]?.hold ?? false)
        }
        Page(bottom: 24) {
            BackBar(icon: "x", label: "Close") {
                app.train = nil
            }
            Heading(session.name, .hero)
                .accessibilityAddTraits(.isHeader)
            Text("\(Copy.count(lines.filter(\.kept).count, "exercise")), about \(Copy.minutes(minutes)).")
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 12)
            quietLine
            let shorter = [45, 30, 20].filter { $0 < app.day.minutes }
            if !shorter.isEmpty {
                FieldLabel("How long have you got?")
                ChipFlow(options: [(nil, "All of it")] + shorter.map { ($0, "\($0) min") }) { value in
                    budget == value
                } pick: { value in
                    budget = value
                }
            }
            VStack(alignment: .leading, spacing: 14) {
                ForEach(lines) { line in
                    PreviewRow(line: line, first: app.app.sessions.isEmpty)
                }
            }
            .padding(.top, 28)
            if lines.isEmpty {
                Text("Nothing planned yet. Pick moves in the library, or build a plan for the week.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
            }
        }
        .safeAreaInset(edge: .bottom) {
            TButton("Start, about \(Copy.minutes(minutes))", fill: true) {
                start(lines)
            }
            .disabled(starting || lines.isEmpty)
            .accessibilityIdentifier("begin")
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
            .background(palette.bg)
        }
    }

    @ViewBuilder private var quietLine: some View {
        if let hurt = app.app.hurt {
            NoteLine(icon: "body", title: "Adjusted for your \(hurt.area.lowercased())", note: "Lighter sets, and records stay quiet.", action: "See changes") {
                app.sheet = .adjusted
            }
        } else if app.app.day.easy {
            NoteLine(icon: "sun", title: "Easy day", note: "About 80% of last time. Reps the same.", action: "Undo") {
                app.setEasyDay(false)
            }
        }
    }

    private func start(_ lines: [FitLine]) {
        starting = true
        Haptics.prepare()
        Task {
            await app.startWorkout(lines)
            starting = false
        }
    }
}

/// A quiet fact about today with one thing to do about it.
struct NoteLine: View {
    let icon: String
    let title: String
    let note: String
    let action: String
    let act: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 14) {
            Icon(icon, size: 22)
                .foregroundStyle(palette.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .type(.bodyStrong)
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
            Spacer(minLength: 0)
            LinkButton(action, action: act)
        }
        .padding(.top, 24)
    }
}

private struct PreviewRow: View {
    let line: FitLine
    /// The first session ever says why each move is there.
    let first: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let slug = line.line.exercise
        if let move = app.catalogue[slug] {
            Button {
                app.sheet = .move(slug, .preview)
            } label: {
                Row(tile: .thumb(slug), title: move.name, note: note(move), strike: !line.kept) {
                    if line.kept {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(target(move))
                                .type(.smallStrong)
                                .foregroundStyle(palette.text)
                            if let bump {
                                Text(bump)
                                    .type(.caption)
                                    .foregroundStyle(palette.accent)
                            }
                        }
                        .multilineTextAlignment(.trailing)
                    }
                }
            }
            .buttonStyle(.press)
        }
    }

    private var bump: String? {
        guard !app.app.isQuiet(on: app.today), line.line.weightKg == nil, let kg = app.app.lifts[line.line.exercise]?.bumpKg, kg > 0 else {
            return nil
        }
        return app.app.prefs[line.line.exercise]?.machine == nil ? "+\(app.unit.full(kg))" : "Next weight up"
    }

    private func target(_ move: Move) -> String {
        let sets = app.app.prefill(line.line, sets: line.sets, move: move, on: app.today)
        guard let one = sets.first else {
            return ""
        }
        return SetWords(move: move, unit: app.unit).plan(sets: line.sets, reps: one.reps, weightKg: one.weightKg)
    }

    private func note(_ move: Move) -> String {
        if !line.kept {
            return "Cut today"
        }
        if first {
            return MoveWords.why(move)
        }
        if let lift = app.app.lifts[move.slug], !lift.lastSets.isEmpty {
            return "Last time \(SetWords(move: move, unit: app.unit).many(lift.lastSets))"
        }
        return "First time"
    }
}

/// Plain words about a move.
enum MoveWords {
    static func why(_ move: Move) -> String {
        switch move.muscle {
        case "Legs":
            return "Strong legs and balance."
        case "Back":
            return "A strong back for daily life."
        case "Chest":
            return "Push strength for everyday tasks."
        case "Shoulders":
            return "Stable shoulders overhead."
        case "Glutes":
            return "Power from the hips."
        case "Core":
            return "A steady core under load."
        default:
            return "Arms that keep up with the work."
        }
    }

    /// "Legs, barbell"
    static func line(_ move: Move) -> String {
        "\(move.muscle), \(move.equipment.lowercased())"
    }
}
