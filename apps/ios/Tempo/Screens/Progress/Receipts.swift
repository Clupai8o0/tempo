import SwiftUI
import TempoCore

/// One week added up.
struct WeekFacts: Identifiable {
    let week: LocalDay
    let sessions: [SessionRow]
    /// This week is measured against the goal as it is now, an earlier one against the goal it had.
    let goal: Int

    init(week: LocalDay, sessions: [SessionRow], now: (day: LocalDay, goal: Int)) {
        self.week = week
        self.sessions = sessions
        goal = week == now.day.weekStart ? now.goal : sessions.last?.weekGoalThen ?? now.goal
    }

    var id: Int { week.number }
    /// Days trained, which is what a week goal counts.
    var days: Int { Set(sessions.map(\.localDay)).count }
    var sets: Int { sessions.reduce(0) { $0 + $1.sets } }
    var volumeKg: Double { sessions.reduce(0) { $0 + $1.volumeKg } }
    var minutes: Int { sessions.reduce(0) { $0 + $1.minutes } }
    var records: Int { sessions.reduce(0) { $0 + $1.records } }
    var name: String { "Week of \(DateSpan.words(week, week + 6))" }

    /// Every week with a session in it, newest first.
    static func all(_ sessions: [SessionRow], now: (day: LocalDay, goal: Int)) -> [WeekFacts] {
        Dictionary(grouping: sessions, by: \.localDay.weekStart).map { WeekFacts(week: $0, sessions: $1, now: now) }.sorted { $0.week > $1.week }
    }
}

struct ReceiptsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let weeks = WeekFacts.all(app.app.sessions, now: (app.today, app.app.weekGoal))
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            ScreenTitle("Weekly receipts", note: "One calm summary for every week you trained.")
            if weeks.isEmpty {
                Text("The first one appears after your first session.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 28)
            }
            LazyVStack(alignment: .leading, spacing: 6) {
                ForEach(weeks) { week in
                    Button {
                        app.sheet = .receipt(week.week)
                    } label: {
                        Row(tile: nil, title: week.week == app.today.weekStart ? "This week so far" : week.name, note: note(week))
                    }
                    .buttonStyle(.press)
                }
            }
            .padding(.top, 20)
        }
    }

    private func note(_ week: WeekFacts) -> String {
        var parts = ["\(week.days) of \(week.goal) days", Copy.count(week.sets, "set")]
        if week.volumeKg > 0 {
            parts.append("\(Copy.compact(app.unit.amount(week.volumeKg))) \(app.unit.rawValue)")
        }
        return parts.joined(separator: ", ")
    }
}

/// The large title of a pushed screen, under its back button.
struct ScreenTitle: View {
    let title: String
    var note: String?
    @Environment(\.palette) private var palette

    init(_ title: String, note: String? = nil) {
        self.title = title
        self.note = note
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(title, .hero)
                .accessibilityAddTraits(.isHeader)
            if let note {
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReceiptSheet: View {
    let week: LocalDay
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var jump: LiftTrend?
    @State private var picture: ReceiptPicture?

    var body: some View {
        let facts = WeekFacts(
            week: week, sessions: app.app.sessions.filter { $0.localDay.weekStart == week }, now: (app.today, app.app.weekGoal)
        )
        SheetBody(nil) {
            ReceiptCard(facts: facts, rows: rows(facts), foot: foot(facts))
            HStack(spacing: 12) {
                if let picture {
                    ShareLink(item: picture, preview: SharePreview(facts.name, image: Image(uiImage: picture.image))) {
                        Text("Save as image")
                            .type(.bodyStrong)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .overlay {
                                Capsule().strokeBorder(palette.surface3, lineWidth: 1.5)
                            }
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.press)
                }
                TButton("Done", fill: true) {
                    app.sheet = nil
                }
            }
            .padding(.top, 24)
        }
        .task {
            jump = try? await app.store?.biggestJump(week: week)
            draw(facts)
        }
    }

    private func rows(_ facts: WeekFacts) -> [FactRow.Content] {
        var rows = [
            FactRow.Content(name: "Days trained", value: "\(facts.days) of \(facts.goal)"),
            FactRow.Content(name: "Sets", value: Copy.grouped(facts.sets)),
        ]
        if facts.volumeKg > 0 {
            rows.append(.init(name: "Volume", value: "\(Copy.compact(app.unit.amount(facts.volumeKg))) \(app.unit.rawValue)"))
        }
        if facts.minutes > 0 {
            rows.append(.init(name: "Time", value: Copy.minutes(facts.minutes)))
        }
        if facts.records > 0 {
            rows.append(.init(name: "New bests", value: "\(facts.records)"))
        }
        if let jump, let name = app.catalogue[jump.exercise]?.name {
            rows.append(.init(name: "Biggest jump", value: "\(name) +\(app.unit.full(jump.gainKg))"))
        }
        return rows
    }

    private func foot(_ facts: WeekFacts) -> String {
        let trained = trained
        if facts.goal > 0 && facts.days >= facts.goal {
            return "Goal met. \(trained)"
        }
        return week == app.today.weekStart ? "Still going. \(trained)" : "A short week still counts. \(trained)"
    }

    /// An older week's receipt counts up to that week, so it says the same thing whenever it is opened.
    private var trained: String {
        guard week < app.today.weekStart else {
            return "Trained in \(app.day.weeksTrained) of the last 12 weeks."
        }
        let sessions = app.app.sessions.map { WeekSession(localDay: $0.localDay, weekGoalThen: $0.weekGoalThen) }
        return "Trained in \(Weeks.weeksTrained(today: week, sessions: sessions)) of the 12 weeks up to then."
    }

    /// The same card, drawn once as a picture for the share sheet.
    private func draw(_ facts: WeekFacts) {
        let card = ReceiptCard(facts: facts, rows: rows(facts), foot: foot(facts), signed: true)
            .padding(28)
            .frame(width: 390)
            .background(palette.bg)
            .environment(\.palette, palette)
            .foregroundStyle(palette.text)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let image = renderer.uiImage {
            picture = ReceiptPicture(image: image)
        }
    }
}

struct ReceiptPicture: Transferable {
    let image: UIImage

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { picture in
            picture.image.pngData() ?? Data()
        }
    }
}

private struct ReceiptCard: View {
    let facts: WeekFacts
    let rows: [FactRow.Content]
    let foot: String
    /// Adds the logo, for the saved picture.
    var signed = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if signed {
                Icon("logo", size: 26)
                    .foregroundStyle(palette.accent)
                    .padding(.bottom, 22)
            }
            Text(facts.name)
                .type(.smallStrong)
                .foregroundStyle(palette.muted)
            Heading("Your week", .hero)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 10)
            VStack(spacing: 18) {
                ForEach(rows, id: \.name) { row in
                    FactRow(row: row)
                }
            }
            .padding(.top, 28)
            Text(foot)
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 26)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
