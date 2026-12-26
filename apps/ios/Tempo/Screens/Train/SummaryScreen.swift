import SwiftUI
import TempoCore

/// The finish page: one big number, the few facts around it, and what changes next time.
struct SummaryScreen: View {
    let model: SummaryModel
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    private var summary: SessionSummary { model.summary }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Heading(title, .hero)
                    .frame(maxWidth: typeSize < .accessibility1 ? 235 : .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 76)
                Heading(big.number, .giant)
                    .foregroundStyle(palette.accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, 92)
                Text(big.line)
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 22)
                stats
                    .padding(.top, 36)
                if let comparison {
                    Text(comparison)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.top, 14)
                }
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(model.medals, id: \.self) { medal in
                        Unlock(mark: medal.track.mark(medal.step), title: "Medal: \(medal.track.medal(medal.step, app.unit))", note: note(medal))
                    }
                    ForEach(model.earned, id: \.self) { milestone in
                        Unlock(icon: milestone.icon, title: "Milestone: \(milestone.title)", note: milestone.how)
                    }
                    if let bests {
                        Unlock(icon: "bolt", title: bests, note: "Saved to Progress")
                    }
                    if model.gap == nil {
                        Unlock(icon: "calendar", title: week.title, note: week.note)
                    }
                }
                .padding(.top, 28)
                feel
                nextTime
                TButton("Done", fill: true) {
                    app.train = nil
                    app.tab = .home
                }
                .accessibilityIdentifier("summary-done")
                .padding(.top, 36)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 24)
            .background(alignment: .topTrailing) {
                if typeSize < .accessibility1 {
                    Art(name: Figures.art(for: app.catalogue[artMove], person: app.person))
                        .frame(width: 320, height: 380, alignment: .topTrailing)
                        .offset(x: 96, y: 40)
                }
            }
        }
        .scrollIndicators(.hidden)
        .clipped()
    }

    // MARK: Words

    private var artMove: String {
        if case .best(let exercise, _, _) = summary.hero {
            return exercise
        }
        return summary.exercises.first ?? ""
    }

    private var title: String {
        if model.isFirst {
            return "First one, done."
        }
        if model.gap != nil {
            return "Good to have you back, \(app.firstName)."
        }
        return "\(summary.planName ?? "Workout"), done."
    }

    private var big: (number: String, line: String) {
        if model.isFirst {
            let count = summary.exercises.count
            return ("\(count)", count == 1 ? "exercise learned today" : "exercises learned today")
        }
        if model.gap != nil {
            return ("\(app.day.weekDone)", "of \(app.app.weekGoal) this week. Breaks happen.")
        }
        switch summary.hero {
        case .best(let exercise, let kg, let up):
            let name = app.catalogue[exercise]?.name.lowercased() ?? "lift"
            let rise = up.map { " Up \(app.unit.full($0))." } ?? ""
            return (app.unit.text(kg), "\(app.unit.rawValue) \(name), your best.\(rise)")
        case .volume(let kg):
            return (Copy.compact(app.unit.amount(kg)), "\(app.unit.rawValue) moved in total")
        case .reps(let reps):
            return (Copy.grouped(reps), reps == 1 ? "rep in total" : "reps in total")
        case .seconds(let seconds):
            return (Copy.clock(seconds), "held in total")
        }
    }

    private func note(_ medal: MedalGain) -> String {
        medal.next.map { "The next one is at \(medal.track.amount($0, app.unit))" } ?? "That was the last one. Every medal earned."
    }

    private var week: (title: String, note: String) {
        let goal = app.app.weekGoal
        let done = app.day.weekDone
        if app.app.isOnBreak(on: app.today) {
            return ("Your week goal is paused", "This one still counts in your history.")
        }
        if done >= goal {
            return ("Week goal hit", "\(done) of \(goal) this week.")
        }
        return ("\(done) of \(goal) this week", goal - done == 1 ? "One more by Sunday meets your week goal." : "\(goal - done) more by Sunday meets your week goal.")
    }

    /// Bests beyond the one in the big number, by name.
    private var bests: String? {
        var names: [String] = []
        for best in summary.bests where best.exercise != artMove || !isBestHero {
            if let name = app.catalogue[best.exercise]?.name, !names.contains(name) {
                names.append(name)
            }
        }
        guard !names.isEmpty else {
            return nil
        }
        return names.count <= 2 ? "New best: \(Copy.list(names))" : "\(names.count) more personal bests"
    }

    private var isBestHero: Bool {
        if case .best = summary.hero {
            return !model.isFirst && model.gap == nil
        }
        return false
    }

    private var comparison: String? {
        guard let old = summary.comparison else {
            return nil
        }
        var changes: [String] = []
        if abs(old.volumeKg) >= 1 {
            changes.append("\(old.volumeKg > 0 ? "+" : "")\(app.unit.total(old.volumeKg)) \(app.unit.rawValue)")
        }
        if old.sets != 0 {
            changes.append("\(old.sets > 0 ? "+" : "")\(Copy.count(old.sets, abs(old.sets) == 1 ? "set" : "sets", "sets"))")
        }
        let last = "\(old.planName ?? "last time"), \(Copy.short(old.localDay))"
        return changes.isEmpty ? "Same as \(last)" : "\(changes.joined(separator: ", ")) against \(last)"
    }

    private var stats: some View {
        FlowLayout(spacing: 28) {
            Stat(name: "Time", value: "\(summary.minutes)", unit: "min")
            Stat(name: "Sets", value: "\(summary.sets)", unit: nil)
            if summary.volumeKg > 0 {
                Stat(name: "Volume", value: Copy.compact(app.unit.amount(summary.volumeKg)), unit: app.unit.rawValue)
            } else if summary.reps > 0 {
                Stat(name: "Reps", value: Copy.grouped(summary.reps), unit: nil)
            }
            if let rpe = summary.averageRpe {
                Stat(name: "Effort", value: Copy.number(rpe), unit: "RPE")
            }
        }
    }

    private var feel: some View {
        VStack(alignment: .leading, spacing: 0) {
            FieldLabel("How did it feel?")
            ChipFlow(options: ["Easy", "Good", "Hard"].map { ($0, $0) }) { value in
                model.feel == value
            } pick: { value in
                model.pick(value)
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder private var nextTime: some View {
        if !model.next.isEmpty {
            FieldLabel("Next time")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(model.next, id: \.exercise) { next in
                    Text(line(next))
                        .type(.body)
                }
            }
        } else if summary.quiet {
            Text("A quiet session. Your bests and next loads stay as they were.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 18)
        }
    }

    private func line(_ next: NextTime) -> String {
        let name = app.catalogue[next.exercise]?.name.lowercased() ?? "that move"
        let machine = app.app.prefs[next.exercise]?.machine
        let more = machine == nil ? "\(app.unit.full(next.kg)) more on \(name)" : "The next weight up on \(name)"
        if next.why == "easy" {
            return "\(more), it felt easy."
        }
        return "\(more), top sets were at RPE \(Copy.number(next.topRpe ?? 7))."
    }
}

/// A small label over a large number.
struct Stat: View {
    let name: String
    let value: String
    var unit: String?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name)
                .type(.small)
                .foregroundStyle(palette.muted)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Heading(value, .stat)
                    .monospacedDigit()
                if let unit {
                    Text(unit)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Unlock: View {
    var icon = "star"
    /// The number on a medal, in place of the icon.
    var mark: String?
    let title: String
    let note: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 14) {
            if let mark {
                StepMedal(text: mark, size: 52)
            } else {
                Medal(icon: icon, size: 52)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .type(.bodyStrong)
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
