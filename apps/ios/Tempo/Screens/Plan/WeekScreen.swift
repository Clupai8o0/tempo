import SwiftUI
import TempoCore

/// Seven days and what is trained on each. It repeats every week until it is changed.
struct WeekScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let monday = app.today.weekStart
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            Heading("Your week", .hero)
                .accessibilityAddTraits(.isHeader)
            Text("\(DateSpan.words(monday, monday + 6)). It repeats until you change it.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 12)
            VStack(spacing: 4) {
                ForEach(1...7, id: \.self) { weekday in
                    DayRow(day: monday + (weekday - 1))
                }
            }
            .padding(.top, 24)
            TButton("Make a new plan", fill: true) {
                app.open(.newPlan(weekday: nil))
            }
            .accessibilityIdentifier("new-plan")
            .padding(.top, 28)
            if !app.app.plans.isEmpty {
                SectionHead("Your plans")
                VStack(spacing: 8) {
                    ForEach(app.app.plans) { plan in
                        Button {
                            app.open(.plan(plan.id))
                        } label: {
                            Row(tile: plan.items.first.map { .thumb($0.exercise) } ?? .icon("calendar"), title: plan.name, note: PlanWords.note(plan, week: app.app.week))
                        }
                        .buttonStyle(.press)
                    }
                }
            }
        }
        .background(palette.bg)
    }
}

enum DateSpan {
    /// "9 to 15 November", "30 November to 6 December"
    static func words(_ first: LocalDay, _ last: LocalDay) -> String {
        first.ymd.month == last.ymd.month ? "\(first.ymd.day) to \(Copy.date(last))" : "\(Copy.date(first)) to \(Copy.date(last))"
    }
}

enum PlanWords {
    /// "3 exercises. Monday and Friday."
    static func note(_ plan: Plan, week: [Int: String]) -> String {
        let days = (1...7).filter { week[$0] == plan.id }
        let count = Copy.count(plan.items.count, "exercise")
        return days.isEmpty ? "\(count). Not on a day yet." : "\(count). \(Copy.list(days.map(Copy.weekday)))."
    }
}

private struct DayRow: View {
    let day: LocalDay
    @ScaledMetric(relativeTo: .title2) private var dateWidth = 52.0
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let plan = SessionPlan.weekPlan(on: day, in: app.app)
        let today = day == app.today
        let trained = app.day.trained[day.weekday - 1]
        Button {
            app.sheet = .pickPlan(weekday: day.weekday)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(Copy.weekday(day).prefix(1))
                        .font(.custom(FontName.displayBold, size: 28, relativeTo: .title2))
                        .foregroundStyle(today ? palette.accent : palette.text)
                    Text("\(day.ymd.day)")
                        .type(.caption)
                        .foregroundStyle(palette.muted)
                }
                .frame(width: dateWidth, alignment: .leading)
                Text(plan?.name ?? "Rest")
                    .type(plan == nil ? .body : .bodyStrong)
                    .foregroundStyle(today && plan != nil ? palette.accent : (plan == nil ? palette.muted : palette.text))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if trained {
                    Icon("check", size: 20)
                        .foregroundStyle(palette.accent)
                }
            }
            .frame(minHeight: 58)
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Copy.weekday(day))\(today ? ", today" : "")")
        .accessibilityValue("\(plan?.name ?? "Rest")\(trained ? ", trained" : "")")
        .accessibilityHint("Changes this day")
        .accessibilityIdentifier("day-\(day.weekday)")
    }
}

/// What is trained on one weekday.
struct PickPlanSheet: View {
    let weekday: Int
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let current = app.app.week[weekday]
        SheetBody("Every \(Copy.weekday(weekday))", note: "Pick a plan, or make it a rest day.") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(app.app.plans) { plan in
                    choice(
                        plan.items.first.map { .thumb($0.exercise) } ?? .icon("calendar"), title: plan.name,
                        note: Copy.count(plan.items.count, "exercise"), on: plan.id == current
                    ) {
                        set(plan.id)
                    }
                }
                choice(.icon("pause"), title: "Rest", note: "Rest is part of the plan", on: current == nil) {
                    set(nil)
                }
            }
            .padding(.top, 20)
            if let plan = app.app.plans.first(where: { $0.id == current }) {
                TButton("Edit \(plan.name)", kind: .soft, fill: true) {
                    app.sheet = nil
                    app.open(.plan(plan.id))
                }
                .padding(.top, 20)
            }
            TButton("Make a new plan", kind: app.app.plans.isEmpty ? .accent : .ghost, fill: true) {
                app.sheet = nil
                app.open(.newPlan(weekday: weekday))
            }
            .padding(.top, current == nil ? 20 : 10)
        }
    }

    private func choice(_ tile: RowTile.Content, title: String, note: String, on: Bool, act: @escaping () -> Void) -> some View {
        Button {
            Haptics.tick()
            act()
        } label: {
            Row(tile: tile, title: title, note: note) {
                if on {
                    Icon("check", size: 20)
                        .foregroundStyle(palette.accent)
                }
            }
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func set(_ planId: String?) {
        let weekday = weekday
        app.sheet = nil
        app.change { try await $0.setWeekSlot(weekday: weekday, planId: planId, now: Date()) }
    }
}
