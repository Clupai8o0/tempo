import SwiftUI
import TempoCore

/// Today: the session, the food, the week, and what comes next.
struct HomeScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    private var gap: Int? {
        app.day.daysSinceLast.flatMap { $0 >= 14 ? $0 : nil }
    }

    var body: some View {
        let onBreak = app.app.isOnBreak(on: app.today)
        Page {
            ScreenHeader(
                title: Greeting.title(name: app.firstName, sessions: app.app.sessions.count, doneToday: app.day.todays != nil),
                note: Copy.long(app.today), avatar: app.person?.avatar ?? "initials", name: app.firstName
            ) {
                app.pick(.you)
            }
            VStack(alignment: .leading, spacing: 12) {
                if let hurt = app.app.hurt, app.workout == nil {
                    HurtCard(hurt: hurt)
                }
                if app.app.day.easy && app.workout == nil && app.day.todays == nil {
                    EasyDayLine()
                }
                if app.workout != nil {
                    TodayCard()
                } else if let done = app.day.todays {
                    DoneCard(session: done)
                } else if onBreak {
                    BreakCard()
                } else if let gap, !app.app.day.easy {
                    WelcomeBackCard(gap: gap)
                } else {
                    TodayCard()
                }
            }
            .rise()
            SectionHead("Food")
            FoodCard()
            SectionHead("This week")
            WeekBlock(gap: gap, onBreak: onBreak)
            UpNext()
        }
    }
}

enum Greeting {
    static func title(name: String, sessions: Int, doneToday: Bool, now: Date = Date()) -> String {
        if doneToday {
            return sessions == 1 ? "Nice start, \(name)" : "Nice work, \(name)"
        }
        if sessions == 0 {
            return "Hi, \(name)"
        }
        switch Calendar.current.component(.hour, from: now) {
        case 4..<12:
            return "Morning, \(name)"
        case 12..<18:
            return "Afternoon, \(name)"
        default:
            return "Evening, \(name)"
        }
    }
}

/// The accent panel: today's session, or the way back into a live one.
private struct TodayCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let session = app.day.session
        let live = app.workout
        VStack(alignment: .leading, spacing: 20) {
            FieldCard {
                VStack(alignment: .leading, spacing: 0) {
                    if let label = label(session, live: live != nil) {
                        Text(label)
                            .type(.smallStrong)
                            .opacity(0.85)
                            .padding(.bottom, 8)
                    }
                    Heading(live?.open.planName ?? session.name, .poster)
                        .frame(maxWidth: typeSize < .accessibility1 ? 210 : .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    Text(meta(session, live: live))
                        .font(.custom(FontName.sansMedium, size: 14, relativeTo: .subheadline))
                        .frame(maxWidth: typeSize < .accessibility1 ? 150 : .infinity, alignment: .leading)
                        .padding(.top, 12)
                    Spacer(minLength: 24)
                    TButton(buttonTitle(session, live: live != nil), icon: "arrow", kind: .onField) {
                        app.openTraining()
                    }
                    .accessibilityIdentifier("start-workout")
                }
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: 368, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    if typeSize < .accessibility1 {
                        Art(name: Figures.art(for: app.catalogue[session.lines.first?.exercise ?? ""], person: app.person), onAccent: true)
                            .frame(maxWidth: 300, maxHeight: 340, alignment: .bottomTrailing)
                            .offset(x: 34, y: 14)
                    }
                }
            }
            if !session.lines.isEmpty && live == nil {
                Text(moveNames(session))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .lineSpacing(3)
            }
        }
    }

    @Environment(\.palette) private var palette

    private func label(_ session: SessionPlan, live: Bool) -> String? {
        if live {
            return "In progress"
        }
        if app.app.sessions.isEmpty {
            return "Start here"
        }
        return session.isRestDay ? "Rest day" : nil
    }

    private func meta(_ session: SessionPlan, live: WorkoutModel?) -> String {
        if let live {
            let progress = live.open.progress
            return "\(progress.done) of \(Copy.count(progress.total, "set")) done."
        }
        let count = Copy.count(session.lines.count, "exercise")
        let size = "\(count), about \(Copy.minutes(app.day.minutes))"
        if app.app.sessions.isEmpty {
            return "Easy. \(size), picked for \(Kit.phrase(app.person?.kit ?? []))"
        }
        if session.isRestDay {
            return "Planned rest. Train anyway if you like."
        }
        if app.app.isQuiet(on: app.today) {
            return "Lighter today. \(size)"
        }
        return session.source == .week ? "From your plan. \(size)" : size
    }

    private func buttonTitle(_ session: SessionPlan, live: Bool) -> String {
        if live {
            return "Back to your workout"
        }
        if app.app.sessions.isEmpty {
            return "See the session"
        }
        return session.isRestDay ? "Train anyway" : "Start workout"
    }

    private func moveNames(_ session: SessionPlan) -> String {
        session.lines.compactMap { app.catalogue[$0.exercise]?.name }.joined(separator: ", ")
    }
}

/// A small label in the accent colour that opens a card.
struct Eyebrow: View {
    let icon: String
    let title: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            Icon(icon, size: 18)
            Text(title)
                .type(.smallStrong)
        }
        .foregroundStyle(palette.accent)
        .padding(.bottom, 10)
    }
}

private struct DoneCard: View {
    let session: SessionRow
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            app.sheet = .session(session)
        } label: {
            Card {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Eyebrow(icon: "check", title: "Done today")
                        Heading("\(session.planName ?? "Your session"), \(Copy.minutes(session.minutes))", .section)
                        Text(note)
                            .type(.small)
                            .foregroundStyle(palette.text2)
                            .padding(.top, 6)
                    }
                    Spacer(minLength: 0)
                    RowChevron()
                }
            }
        }
        .buttonStyle(.press)
        LinkButton("Train again") {
            app.openTraining()
        }
        .padding(.leading, 4)
    }

    private var note: String {
        var parts = [Copy.count(session.sets, "set")]
        if session.volumeKg > 0 {
            parts.append("\(app.unit.total(session.volumeKg)) \(app.unit.rawValue)")
        }
        if session.records > 0 {
            parts.append(Copy.count(session.records, "new best"))
        }
        return parts.joined(separator: ", ")
    }
}

/// After two weeks or more: a plain hello and a lighter way in.
private struct WelcomeBackCard: View {
    let gap: Int
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let last = app.today + -gap
        let session = app.day.session
        Card {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(icon: "sun", title: "Welcome back")
                Heading("Your last session was \(Copy.long(last)).", .section)
                    .lineSpacing(3)
                Text("\(session.name). \(Copy.count(session.lines.count, "exercise")), about \(Copy.minutes(app.day.minutes)).")
                    .type(.small)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                TButton("Ease back in, lighter loads", fill: true) {
                    var flag = app.app.day
                    flag.easy = true
                    let saved = flag
                    Task {
                        if await app.change({ try await $0.setDayFlag(saved, now: Date(), zone: .current) }).value {
                            app.openTraining()
                        }
                    }
                }
                .padding(.top, 20)
                TButton("Copy last time's loads", kind: .ghost, fill: true) {
                    app.openTraining()
                }
                .padding(.top, 10)
            }
        }
    }
}

private struct BreakCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 0) {
                Eyebrow(icon: "pause", title: "Your week goal is paused")
                Heading("On a break until \(Copy.date(app.app.breakUntil ?? app.today))", .section)
                Text("Rest is training too. Come back whenever you are ready.")
                    .type(.small)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                TButton("End break early", kind: .soft, fill: true) {
                    app.change { try await $0.endBreak(now: Date()) }
                }
                .padding(.top, 20)
            }
        }
        LinkButton("Train anyway") {
            app.openTraining()
        }
        .padding(.leading, 4)
    }
}

private struct HurtCard: View {
    let hurt: Hurt
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            app.sheet = .adjusted
        } label: {
            Card {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Eyebrow(icon: "body", title: "Adjusted for your \(hurt.area.lowercased())")
                        Text(hurt.untilDay == app.today ? "For today. Records stay quiet." : "Until \(Copy.long(hurt.untilDay)). Records stay quiet.")
                            .type(.small)
                            .foregroundStyle(palette.text2)
                    }
                    Spacer(minLength: 0)
                    RowChevron()
                }
            }
        }
        .buttonStyle(.press)
        .accessibilityHint("Shows what changed")
    }
}

private struct EasyDayLine: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 8) {
            Icon("sun", size: 18)
                .foregroundStyle(palette.accent)
            Text("Easy day. Lighter sets, and records stay quiet.")
                .type(.small)
                .foregroundStyle(palette.text2)
            Spacer(minLength: 0)
            LinkButton("Undo") {
                app.setEasyDay(false)
            }
        }
        .padding(.horizontal, 4)
    }
}

extension AppModel {
    func setEasyDay(_ easy: Bool) {
        var flag = app.day
        flag.easy = easy
        let saved = flag
        change { try await $0.setDayFlag(saved, now: Date(), zone: .current) }
    }
}

/// The week goal, the days, and the run of kept sessions.
private struct WeekBlock: View {
    let gap: Int?
    let onBreak: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Button {
                app.sheet = .weekGoal
            } label: {
                GoalLine(
                    done: app.day.weekDone, goal: app.app.weekGoal, paused: onBreak, note: note
                )
            }
            .buttonStyle(.press)
            .accessibilityHint("Changes your week goal")
            if !app.app.sessions.isEmpty {
                WeekStrip(trained: app.day.trained, today: app.today.weekday - 1)
                StreakLine()
            }
        }
    }

    private var note: String {
        let goal = app.app.weekGoal
        if onBreak {
            return "Nothing is counting against you."
        }
        if app.app.sessions.isEmpty {
            return "Your goal: \(Copy.count(goal, "day")) a week. Change it anytime."
        }
        if gap != nil {
            return "Your week goal stays at \(goal). No catching up."
        }
        let left = goal - app.day.weekDone
        if app.day.todays != nil && left > 0 {
            let more = left == 1 ? "One more by Sunday." : "\(left) more by Sunday."
            guard let next = app.day.next, next.day.weekStart == app.today.weekStart else {
                return more
            }
            return "\(more) \(Copy.weekday(next.day)) is planned."
        }
        return "Trained in \(app.day.weeksTrained) of the last 12 weeks."
    }
}

/// "2 of 3 this week" with its pills.
struct GoalLine: View {
    let done: Int
    let goal: Int
    var paused = false
    let note: String
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize < .accessibility1
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 16)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
        layout {
            GoalPills(done: done, goal: goal, paused: paused)
            VStack(alignment: .leading, spacing: 4) {
                Heading(title, .number)
                    .minimumScaleFactor(0.8)
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if paused {
            return "Week goal paused"
        }
        return done >= goal ? "Week goal hit" : "\(done) of \(goal) this week"
    }
}

private struct StreakLine: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let streak = app.day.streak
        if streak.count >= 2 && !app.app.isOnBreak(on: app.today) {
            HStack(spacing: 12) {
                Icon("flame", size: 22)
                    .foregroundStyle(palette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(streak.count) in a row")
                        .type(.bodyStrong)
                    Text(line(streak))
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func line(_ streak: StreakState) -> String {
        guard streak.missedLast, let day = streak.keepBy else {
            return "Never miss twice."
        }
        return "Missed one. Train by \(day == app.today ? "tonight" : Copy.weekday(day)) to keep your \(streak.count)."
    }
}

private struct UpNext: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let next = app.day.next {
            SectionHead("Up next")
            Button {
                app.open(.week)
            } label: {
                Row(
                    tile: next.moves.first.map { .thumb($0) } ?? .icon("calendar"),
                    title: "\(next.day == app.today + 1 ? "Tomorrow" : Copy.weekday(next.day)), \(next.name)",
                    note: next.moves.prefix(3).compactMap { app.catalogue[$0]?.name }.joined(separator: ", ")
                )
            }
            .buttonStyle(.press)
        } else {
            SectionHead("Up next")
            Button {
                app.open(.week)
            } label: {
                Row(tile: .icon("calendar"), title: "Plan your week", note: "Put a session on the days you train")
            }
            .buttonStyle(.press)
        }
    }
}
