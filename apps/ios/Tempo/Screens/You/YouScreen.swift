import SwiftUI
import TempoCore

/// Everything about the person rather than today's session.
struct YouScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(Profiles.self) private var profiles
    @Environment(\.palette) private var palette

    var body: some View {
        let onBreak = app.app.isOnBreak(on: app.today)
        Page {
            ScreenHeader(title: app.firstName, note: since, avatar: app.person?.avatar ?? "initials", name: app.firstName) {
                app.open(.profile)
            }
            SectionHead("This week")
                .padding(.top, -24)
            Button {
                app.sheet = .weekGoal
            } label: {
                GoalLine(done: app.day.weekDone, goal: app.app.weekGoal, paused: onBreak, note: goalNote(onBreak))
            }
            .buttonStyle(.press)
            .accessibilityHint("Changes your week goal")
            SectionLink("Medals", action: "See all") {
                app.open(.medals)
            }
            MedalRow()
            SectionHead("Training")
            VStack(alignment: .leading, spacing: 10) {
                easyDay
                hurt
                rest(onBreak)
                row("calendar", "Weekly receipts", app.app.sessions.isEmpty ? "The first comes after your first session" : "A summary of every week") {
                    app.open(.receipts)
                }
            }
            SectionHead("Food and body")
            VStack(alignment: .leading, spacing: 10) {
                row("target", "Calorie target", targetNote) {
                    app.open(.foodTarget)
                }
                row("scale", "Weight", weightNote) {
                    app.open(.weights)
                }
                row("camera", "Progress pictures", PictureWords.note(app)) {
                    app.open(.pictures)
                }
            }
            SectionHead("App")
            VStack(alignment: .leading, spacing: 10) {
                row("user", "Profile", "Name, goal and equipment") {
                    app.open(.profile)
                }
                row("cloud", "Account", SyncWords.row(profiles.current, app.sync)) {
                    app.open(.account)
                }
                row("gear", "Settings", "Units, text size, motion, theme") {
                    app.open(.settings)
                }
                row("lock", "Your data", "Export or delete everything") {
                    app.open(.data)
                }
            }
        }
    }

    // MARK: Rows

    private func row(_ icon: String, _ title: String, _ note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Row(tile: .icon(icon), title: title, note: note)
        }
        .buttonStyle(.press)
    }

    private var easyDay: some View {
        Toggle(isOn: Binding {
            app.app.day.easy
        } set: { easy in
            app.setEasyDay(easy)
        }) {
            HStack(spacing: 14) {
                RowTile(content: .icon("sun"), active: app.app.day.easy)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Easy day")
                        .type(.bodyStrong)
                    Text("Lighter today, records stay quiet")
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(minHeight: 60)
        }
        .toggleStyle(TToggleStyle())
    }

    private var hurt: some View {
        let now = app.app.hurt
        return Button {
            app.sheet = now == nil ? .hurt : .adjusted
        } label: {
            ActiveRow(
                icon: "body", title: now.map { "Your \($0.area.lowercased()) hurts" } ?? "Something hurts",
                note: now.map { "Adjusted until \(Copy.listed($0.untilDay, today: app.today))" } ?? "Train around it", active: now != nil
            )
        }
        .buttonStyle(.press)
    }

    private func rest(_ onBreak: Bool) -> some View {
        Button {
            app.sheet = .rest
        } label: {
            ActiveRow(
                icon: "pause", title: onBreak ? "On a break" : "Take a break",
                note: onBreak ? "Until \(Copy.listed(app.app.breakUntil ?? app.today, today: app.today))" : "Pause your week goal for a while", active: onBreak
            )
        }
        .buttonStyle(.press)
    }

    // MARK: Words

    private var since: String {
        guard let first = app.app.sessions.first?.localDay else {
            return "Your training, your way"
        }
        let year = first.ymd.year == app.today.ymd.year ? "" : " \(first.ymd.year)"
        return "Training since \(Copy.month(first))\(year)"
    }

    private func goalNote(_ onBreak: Bool) -> String {
        if onBreak {
            return "Nothing is counting against you."
        }
        return app.app.sessions.isEmpty ? "Change it anytime." : "Trained in \(app.day.weeksTrained) of the last 12 weeks."
    }

    private var targetNote: String {
        app.app.food.target.map { "\(Copy.grouped($0.kcal)) kcal a day" } ?? "Not set. You can just log."
    }

    private var weightNote: String {
        guard let last = app.app.food.weighIns.last else {
            return "Add one whenever you like"
        }
        return "\(BodyWords.full(last.weightKg, app.unit)), \(Copy.ago(last.localDay, today: app.app.food.day))"
    }
}

/// A row for something that can be switched on for a while.
private struct ActiveRow: View {
    let icon: String
    let title: String
    let note: String
    let active: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 14) {
            RowTile(content: .icon(icon), active: active)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .type(.bodyStrong)
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if active {
                Text("Now")
                    .type(.smallStrong)
                    .foregroundStyle(palette.accent)
            }
            RowChevron()
        }
        .frame(minHeight: 60)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A section title with one place to go.
struct SectionLink: View {
    let title: String
    let link: String
    let act: () -> Void

    init(_ title: String, action link: String, act: @escaping () -> Void) {
        self.title = title
        self.link = link
        self.act = act
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Heading(title, .section)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            LinkButton(link, action: act)
                .accessibilityLabel("\(link), \(title.lowercased())")
        }
        .padding(.top, 32)
        .padding(.bottom, 6)
    }
}
