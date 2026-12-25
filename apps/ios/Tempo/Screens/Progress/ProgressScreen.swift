import SwiftUI
import TempoCore

/// Is it working? One sentence first, then the numbers behind it.
struct ProgressScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var showsAll = false
    /// The week picked on the chart; this week until one is tapped.
    @State private var week: Int?

    private static let shortList = 8

    var body: some View {
        Page {
            ScreenHeader(title: "Progress", note: "Last 12 weeks", avatar: app.person?.avatar ?? "initials", name: app.firstName) {
                app.pick(.you)
            }
            Statement(ProgressWords.opening(app))
            StatusSection()
            if app.day.volume.contains(where: { $0.sessions > 0 }) {
                weeks
            }
            lifts
            if app.day.muscles.contains(where: { $0.sets > 0 }) {
                muscles
            }
            FoodProgress()
        }
    }

    private var weeks: some View {
        let volume = app.day.volume
        let weighs = volume.contains { $0.kg > 0 }
        let bars = volume.enumerated().map { index, item in
            Bar(
                id: item.week.number, value: weighs ? app.unit.amount(item.kg) : Double(item.sessions),
                label: index == volume.count - 1 ? "Now" : "\(volume.count - 1 - index)w", spoken: "Week of \(Copy.date(item.week))"
            )
        }
        return VStack(alignment: .leading, spacing: 0) {
            SectionHead(weighs ? "Weekly volume" : "Sessions a week", trailing: weighs ? "\(app.unit.rawValue), last 12 weeks" : "Last 12 weeks")
            BarChart(bars: bars, highlight: week ?? volume.last?.week.number, format: { Copy.compact($0) }) { id in
                Haptics.tick()
                week = id
            }
        }
    }

    @ViewBuilder private var lifts: some View {
        let lines = ProgressWords.lifts(app)
        if !lines.isEmpty {
            SectionHead("Your lifts")
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(showsAll ? lines : Array(lines.prefix(Self.shortList))) { line in
                    Button {
                        app.open(.lift(line.id))
                    } label: {
                        Row(tile: .thumb(line.id), title: line.name, note: line.note) {
                            HStack(spacing: 10) {
                                if let gain = line.gain {
                                    Text(gain)
                                        .font(.custom(FontName.display, size: 16, relativeTo: .body))
                                        .foregroundStyle(palette.accent)
                                }
                                RowChevron()
                            }
                        }
                    }
                    .buttonStyle(.press)
                }
            }
            if lines.count > Self.shortList && !showsAll {
                LinkButton("Show all \(lines.count)") {
                    showsAll = true
                }
                .padding(.top, 8)
            }
        }
    }

    private var muscles: some View {
        let most = Double(app.day.muscles.map(\.sets).max() ?? 1)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHead("Last 4 weeks, sets per muscle")
            ForEach(app.day.muscles) { item in
                MuscleRow(name: item.muscle, sets: item.sets, share: Double(item.sets) / max(most, 1))
            }
            if let light = ProgressWords.lightest(app.day.muscles) {
                Statement(light)
                    .padding(.top, 32)
            }
        }
    }
}

private struct MuscleRow: View {
    let name: String
    let sets: Int
    let share: Double
    @Environment(\.palette) private var palette
    @ScaledMetric private var nameWidth = 96.0
    @ScaledMetric private var countWidth = 34.0

    var body: some View {
        HStack(spacing: 14) {
            Text(name)
                .type(.body)
                .lineLimit(1)
                .frame(width: min(nameWidth, 160), alignment: .leading)
            AmountBar(amount: share)
            Text(String(sets))
                .font(.custom(FontName.mono, size: 15, relativeTo: .body))
                .foregroundStyle(palette.text2)
                .frame(width: countWidth, alignment: .trailing)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(Copy.count(sets, "set"))
    }
}

/// A large sentence with the part that matters picked out.
struct Statement: View {
    struct Part {
        let text: String
        var strong = false
    }

    let parts: [Part]
    @Environment(\.palette) private var palette

    init(_ parts: [Part]) {
        self.parts = parts
    }

    var body: some View {
        Text(parts.reduce(into: AttributedString()) { whole, part in
            var piece = AttributedString(part.text)
            piece.foregroundColor = part.strong ? palette.text : palette.muted
            whole += piece
        })
        .type(.statement)
        .lineSpacing(4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The sentences and lines on Progress.
@MainActor
enum ProgressWords {
    struct LiftLine: Identifiable {
        let id: String
        let name: String
        let note: String
        let gain: String?
    }

    static func opening(_ app: AppModel) -> [Statement.Part] {
        let sessions = app.app.sessions
        guard let last = sessions.last else {
            return [.init(text: "Your first session starts this page.", strong: true), .init(text: " Bests and weeks fill in as you log.")]
        }
        guard app.day.weeksTrained > 0 else {
            return [
                .init(text: "Your last session was on \(Copy.date(last.localDay)).", strong: true),
                .init(text: " Everything you did is still here."),
            ]
        }
        let weeks: [Statement.Part] = [
            .init(text: " You trained in "), .init(text: "\(app.day.weeksTrained) of the last 12 weeks.", strong: true),
        ]
        if let best = app.app.progress.trends.first(where: { app.catalogue[$0.exercise] != nil }), let move = app.catalogue[best.exercise] {
            return [
                .init(text: "\(move.name) is up \(app.unit.full(best.gainKg))", strong: true),
                .init(text: " since \(Copy.month(best.firstDay))."),
            ] + weeks
        }
        let recent = sessions.reversed().prefix { app.today - $0.localDay < 30 }
        guard !recent.isEmpty else {
            return Array(weeks.dropFirst().prefix(0)) + [.init(text: "You trained in "), weeks[1]]
        }
        let kg = recent.reduce(0) { $0 + $1.volumeKg }
        let moved = kg > 0 ? " and \(app.unit.total(kg)) \(app.unit.rawValue) moved" : ""
        return [
            .init(text: "\(Copy.count(recent.count, "session"))\(moved)", strong: true), .init(text: " in the last 30 days."),
        ] + weeks
    }

    /// Loaded lifts by their best, heaviest first, then the rest by name.
    static func lifts(_ app: AppModel) -> [LiftLine] {
        let gains = Dictionary(uniqueKeysWithValues: app.app.progress.trends.map { ($0.exercise, $0.gainKg) })
        let known = app.app.lifts.compactMap { slug, row in
            app.catalogue[slug].map { (move: $0, row: row, kg: $0.baseKg > 0 && !$0.assisted ? row.record.heaviestKg : 0) }
        }
        return known
            .sorted { a, b in a.kg != b.kg ? a.kg > b.kg : a.move.name < b.move.name }
            .map { move, row, _ in
                let best = BestWords.best(row.record, move: move, unit: app.unit).map { "Best \($0)" }
                return LiftLine(
                    id: move.slug, name: move.name, note: best ?? "Last \(Copy.ago(row.lastDay, today: app.today))",
                    gain: gains[move.slug].map { "+\(app.unit.full($0))" }
                )
            }
    }

    /// One muscle that is getting clearly less than the others.
    static func lightest(_ muscles: [DayModel.MuscleShare]) -> [Statement.Part]? {
        let total = muscles.reduce(0) { $0 + $1.sets }
        guard total >= 20, let least = muscles.min(by: { $0.sets < $1.sets }), least.sets * muscles.count * 2 < total else {
            return nil
        }
        let verb = least.muscle.hasSuffix("s") ? "have" : "has"
        return [.init(text: "\(least.muscle) \(verb) been light lately.", strong: true)]
    }
}
