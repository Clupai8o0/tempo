import SwiftUI
import TempoCore

struct WeekGoalSheet: View {
    @Environment(AppModel.self) private var app
    @State private var days = 3

    var body: some View {
        SheetBody("Your week goal", note: "Resets every Monday. A missed week never wipes your record.") {
            FieldLabel("Days per week")
            DaysPicker(days: $days)
            TButton("Save", fill: true) {
                let goal = days
                app.sheet = nil
                app.change { try await $0.setWeekGoal(goal, now: Date(), zone: .current) }
            }
            .accessibilityIdentifier("save-goal")
            .padding(.top, 32)
        }
        .onAppear {
            days = app.app.weekGoal
        }
    }
}

struct MilestoneSheet: View {
    let milestone: Milestone
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let day = app.app.milestones[milestone]
        SheetBody(nil) {
            Medal(icon: milestone.icon, earned: day != nil, size: 92)
                .padding(.top, 8)
            Heading(milestone.title, .title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 22)
            Text(milestone.how)
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 8)
            Text(day.map { "Earned \(Copy.long($0))" } ?? milestone.left(in: app.app))
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 6)
            TButton("Done", fill: true) {
                app.sheet = nil
            }
            .padding(.top, 30)
        }
    }
}

/// How long something lasts, picked from three or four plain choices.
private struct Span: Hashable {
    let title: String
    let until: LocalDay
}

struct HurtSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var area: String?
    /// Nil keeps the end that was picked before.
    @State private var span: Int? = 0

    static let areas = ["Neck", "Shoulder", "Elbow", "Wrist", "Back", "Hip", "Knee", "Ankle"]

    var body: some View {
        let spans = [
            Span(title: "Today", until: app.today), Span(title: "This week", until: app.today.weekStart + 6), Span(title: "2 weeks", until: app.today + 14),
        ]
        SheetBody("What hurts?") {
            ChipFlow(options: Self.areas.map { ($0, $0) }) { value in
                area == value
            } pick: { value in
                area = value
            }
            .padding(.top, 20)
            FieldLabel("For how long?")
            ChipFlow(options: spans.enumerated().map { ($0.offset, $0.element.title) }) { value in
                span == value
            } pick: { value in
                span = value
            }
            if span == nil, let hurt = app.app.hurt {
                Text("Now until \(Copy.date(hurt.untilDay)).")
                    .type(.small)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 12)
            }
            Text("Tempo is not medical advice. If it is sharp or getting worse, see a professional.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 24)
            TButton("Adjust my plan", fill: true) {
                guard let area else {
                    return
                }
                let hurt = Hurt(area: area, untilDay: span.map { spans[$0].until } ?? app.app.hurt?.untilDay ?? app.today)
                let turn = app.sheetTurn
                Task {
                    if await app.change({ try await $0.setHurt(hurt, now: Date()) }).value, app.sheetTurn == turn {
                        app.sheet = app.workout == nil ? .adjusted : nil
                    }
                }
            }
            .disabled(area == nil)
            .accessibilityIdentifier("adjust-plan")
            .padding(.top, 20)
        }
        .onAppear {
            if let hurt = app.app.hurt {
                area = hurt.area
                span = spans.firstIndex { $0.until == hurt.untilDay }
            }
        }
    }
}

/// What the sore joint changed in today's session, line by line.
struct AdjustedSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let changes = app.day.session.changes
        SheetBody("\(app.day.session.name), adjusted", note: note) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(changes, id: \.self) { change in
                    line(change)
                }
            }
            .padding(.top, 18)
            Text("Records stay quiet, and every change can be undone.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 18)
            TButton("Looks good", fill: true) {
                app.sheet = nil
            }
            .padding(.top, 20)
            TButton("It feels fine again", kind: .ghost, fill: true) {
                clear()
            }
            .padding(.top, 10)
            LinkButton("Change what hurts") {
                app.sheet = .hurt
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
        }
    }

    private var note: String {
        guard let hurt = app.app.hurt else {
            return "Back to your usual plan."
        }
        let until = hurt.untilDay == app.today ? "for today" : "until \(Copy.long(hurt.untilDay))"
        return "\(hurt.area)-friendly \(until)."
    }

    @ViewBuilder private func line(_ change: HurtChange) -> some View {
        let from = app.catalogue[change.from]?.name ?? "Exercise"
        switch change.kind {
        case .kept:
            Row(tile: .thumb(change.from), title: from, note: "Kept, no change") {
                EmptyView()
            }
        case .swap:
            Row(tile: .thumb(change.to ?? change.from), title: app.catalogue[change.to ?? ""]?.name ?? from, note: "Instead of \(from)") {
                Icon("swap", size: 20)
                    .foregroundStyle(palette.accent)
            }
        case .removed:
            Row(tile: .thumb(change.from), title: from, note: "Removed for now", strike: true) {
                EmptyView()
            }
        }
    }

    private func clear() {
        let old = app.app.hurt
        app.sheet = nil
        app.change { try await $0.clearHurt(now: Date()) }
        app.show(Toast(title: "Back to your usual plan", actionTitle: "Undo")) {
            if let old {
                app.change { try await $0.setHurt(old, now: Date()) }
            }
        }
    }
}

struct BreakSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var weeks = 1

    var body: some View {
        let onBreak = app.app.isOnBreak(on: app.today)
        let until = app.today + 7 * weeks
        SheetBody(onBreak ? "On a break" : "Take a break", note: onBreak
            ? "Until \(Copy.long(app.app.breakUntil ?? app.today)). Nothing is counting against you."
            : "Your week goal pauses and nothing counts against you. You can still log.") {
            FieldLabel(onBreak ? "Change it to" : "For how long?")
            ChipFlow(options: [(1, "1 week"), (2, "2 weeks"), (3, "3 weeks"), (4, "4 weeks")]) { value in
                weeks == value
            } pick: { value in
                weeks = value
            }
            TButton("Pause until \(Copy.date(until))", fill: true) {
                app.sheet = nil
                app.change { try await $0.startBreak(until: until, now: Date()) }
                app.show(Toast(icon: "pause", title: "Your week goal is paused", note: "Until \(Copy.long(until))"))
            }
            .accessibilityIdentifier("start-break")
            .padding(.top, 28)
            if onBreak {
                TButton("End break now", kind: .ghost, fill: true) {
                    app.sheet = nil
                    app.change { try await $0.endBreak(now: Date()) }
                }
                .padding(.top, 10)
            }
        }
    }
}
