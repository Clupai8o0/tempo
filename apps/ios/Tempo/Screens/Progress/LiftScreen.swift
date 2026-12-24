import SwiftUI
import TempoCore

/// One lift on one page: the trend, the bests, and every session.
struct LiftScreen: View {
    let slug: String
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var sessions: [LiftSession]?
    @State private var showsAll = false

    private static let shortList = 12

    var body: some View {
        let move = app.catalogue[slug]
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            Heading(move?.name ?? "This exercise", .hero)
                .accessibilityAddTraits(.isHeader)
            if let move, let sessions {
                let facts = LiftFacts(sessions, move: move, today: app.today)
                if facts.chart.isEmpty {
                    Text(facts.emptyNote)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.top, 10)
                } else {
                    Text(facts.chartNote)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                        .padding(.top, 10)
                    chart(facts)
                }
                if !sessions.isEmpty {
                    VStack(spacing: 18) {
                        ForEach(facts.rows(unit: app.unit), id: \.name) { row in
                            FactRow(row: row)
                        }
                    }
                    .padding(.top, 32)
                    list(sessions, move: move)
                }
            }
        }
        .task(id: app.version) {
            if let found = try? await app.store?.lift(slug: slug) {
                sessions = found
            }
        }
    }

    private func chart(_ facts: LiftFacts) -> some View {
        VStack(spacing: 6) {
            LineChart(points: facts.chart, lastLabel: facts.label(unit: app.unit), height: 170)
            HStack {
                Text(facts.firstMonth)
                Spacer()
                Text(facts.lastMonth)
            }
            .font(.custom(FontName.mono, size: 12, relativeTo: .caption))
            .foregroundStyle(palette.muted)
        }
        .padding(.top, 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(facts.chartNote)
        .accessibilityValue(facts.spoken(unit: app.unit))
    }

    private func list(_ sessions: [LiftSession], move: Move) -> some View {
        let newest = Array(sessions.reversed())
        let words = SetWords(move: move, unit: app.unit)
        return VStack(alignment: .leading, spacing: 0) {
            SectionHead("Sessions", trailing: sessions.count > 1 ? Copy.grouped(sessions.count) : nil)
            LazyVStack(alignment: .leading, spacing: 4) {
                ForEach(showsAll ? newest : Array(newest.prefix(Self.shortList))) { session in
                    Button {
                        if let row = app.app.sessions.last(where: { $0.id == session.id }) {
                            app.sheet = .session(row)
                        }
                    } label: {
                        Row(tile: nil, title: Copy.listed(session.localDay, today: app.today), note: words.many(session.sets.map(\.fact))) {
                            HStack(spacing: 10) {
                                if session.quiet {
                                    Text("Lighter day")
                                        .type(.caption)
                                        .foregroundStyle(palette.muted)
                                }
                                RowChevron()
                            }
                        }
                    }
                    .buttonStyle(.press)
                }
            }
            if newest.count > Self.shortList && !showsAll {
                LinkButton("Show all \(newest.count)") {
                    showsAll = true
                }
                .padding(.top, 8)
            }
        }
    }
}

/// A name on the left and a figure on the right.
struct FactRow: View {
    struct Content {
        let name: String
        let value: String
        var note: String?
    }

    let row: Content
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(row.name)
                .type(.body)
                .foregroundStyle(palette.muted)
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(row.value)
                    .font(.custom(FontName.mono, size: 17, relativeTo: .body))
                    .foregroundStyle(palette.text)
                if let note = row.note {
                    Text(note)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
            }
            .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What the page of one lift shows, worked out from its sessions.
struct LiftFacts {
    private let move: Move
    /// Every session, and the ones that count towards a best.
    private let all: [LiftSession]
    private let counted: [LiftSession]
    private let shown: [LiftSession]
    private let measures: Measure
    let chart: [LineChart.Point]
    /// Said in place of the chart when there is nothing to draw.
    let emptyNote: String

    private enum Measure {
        case weight, help, reps, seconds
    }

    init(_ sessions: [LiftSession], move: Move, today: LocalDay) {
        self.move = move
        let filled = sessions.filter { !$0.sets.isEmpty }
        let quietFree = filled.filter { !$0.quiet }
        all = filled
        counted = quietFree
        let from = today.weekStart + -77
        let window = quietFree.filter { $0.localDay >= from }
        shown = window
        emptyNote = filled.isEmpty
            ? "Log it once and its history starts here."
            : (filled.contains { $0.localDay >= from } ? "Only lighter days in the last 12 weeks." : "Nothing in the last 12 weeks.")
        // A vest on one push-up day does not turn push-ups into a weight lift.
        let measure: Measure = move.hold ? .seconds : (move.assisted ? .help : (move.baseKg > 0 ? .weight : .reps))
        measures = measure
        chart = window.compactMap { session in
            Self.top(session.sets.map(\.fact), measure, assisted: move.assisted).map {
                LineChart.Point(x: Double(session.localDay.number), y: measure == .weight || measure == .help ? $0.weightKg : Double($0.reps))
            }
        }
    }

    /// The best of some sets, the first one when several are as good.
    private static func top(_ sets: [SetFact], _ measure: Measure, assisted: Bool) -> SetFact? {
        sets.reduce(nil) { best, set in
            guard let best else {
                return set
            }
            return below(best, set, measure, assisted: assisted) ? set : best
        }
    }

    private static func below(_ a: SetFact, _ b: SetFact, _ measure: Measure, assisted: Bool) -> Bool {
        switch measure {
        case .weight, .help:
            return a.isBelow(b, assisted: assisted)
        case .reps, .seconds:
            return a.reps < b.reps
        }
    }

    var chartNote: String {
        switch measures {
        case .weight:
            return "Best set each session, 12 weeks"
        case .help:
            return "Least help each session, 12 weeks"
        case .reps:
            return "Most reps each session, 12 weeks"
        case .seconds:
            return "Longest hold each session, 12 weeks"
        }
    }

    var firstMonth: String {
        shown.first.map { String(Copy.month($0.localDay).prefix(3)) } ?? ""
    }

    var lastMonth: String {
        guard shown.count > 1, let last = shown.last else {
            return ""
        }
        return String(Copy.month(last.localDay).prefix(3))
    }

    private func text(_ value: Double, _ unit: WeightUnit) -> String {
        switch measures {
        case .weight, .help:
            return unit.text(value)
        case .reps:
            return Copy.number(value)
        case .seconds:
            return "\(Copy.number(value)) s"
        }
    }

    func label(unit: WeightUnit) -> String? {
        chart.last.map { text($0.y, unit) }
    }

    func spoken(unit: WeightUnit) -> String {
        guard let first = chart.first, let last = chart.last else {
            return ""
        }
        return chart.count == 1 ? text(last.y, unit) : "From \(text(first.y, unit)) to \(text(last.y, unit)) over \(Copy.count(chart.count, "session"))"
    }

    func rows(unit: WeightUnit) -> [FactRow.Content] {
        var rows: [FactRow.Content] = []
        switch measures {
        case .weight:
            if let five = best(where: { $0.reps >= 5 }) {
                rows.append(.init(name: "Best 5 reps", value: unit.text(five.set.weightKg), note: "\(unit.rawValue), \(Copy.short(five.day))"))
            }
            if let single = best(where: { _ in true }) {
                rows.append(.init(name: "Heaviest", value: "\(unit.text(single.set.weightKg)) x \(single.set.reps)", note: "\(unit.rawValue), \(Copy.short(single.day))"))
            }
            if let most = most({ $0.weightKg * Double($0.reps) }), most.total > 0 {
                rows.append(.init(name: "Most volume", value: Copy.compact(unit.amount(most.total)), note: "\(unit.rawValue), \(Copy.short(most.day))"))
            }
        case .help:
            if let least = best(where: { _ in true }) {
                rows.append(.init(name: "Least help", value: "\(unit.text(least.set.weightKg)) x \(least.set.reps)", note: "\(unit.rawValue), \(Copy.short(least.day))"))
            }
        case .reps:
            if let set = best(where: { _ in true }) {
                rows.append(.init(name: "Best set", value: "\(set.set.reps)", note: "reps, \(Copy.short(set.day))"))
            }
            if let most = most({ Double($0.reps) }) {
                rows.append(.init(name: "Most in one session", value: Copy.number(most.total), note: "reps, \(Copy.short(most.day))"))
            }
        case .seconds:
            if let set = best(where: { _ in true }) {
                rows.append(.init(name: "Longest hold", value: "\(set.set.reps)", note: "s, \(Copy.short(set.day))"))
            }
            if let most = most({ Double($0.reps) }) {
                rows.append(.init(name: "Most in one session", value: Copy.clock(Int(most.total)), note: Copy.short(most.day)))
            }
        }
        return rows
    }

    /// The best matching set and the first day it was done.
    private func best(where matches: (SetFact) -> Bool) -> (set: SetFact, day: LocalDay)? {
        var found: (set: SetFact, day: LocalDay)?
        for session in counted {
            for set in session.sets.map(\.fact) where matches(set) && (found.map { Self.below($0.set, set, measures, assisted: move.assisted) } ?? true) {
                found = (set, session.localDay)
            }
        }
        return found
    }

    /// The session that added up to the most. A lighter day counts here, because a total is not a best set.
    private func most(_ amount: (SetFact) -> Double) -> (total: Double, day: LocalDay)? {
        var found: (total: Double, day: LocalDay)?
        for session in all {
            let total = session.sets.reduce(0) { $0 + amount($1.fact) }
            if total > found?.total ?? -1 {
                found = (total, session.localDay)
            }
        }
        return found
    }
}
