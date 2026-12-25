import SwiftUI
import TempoCore

/// Where things stand right now: the week, the next medal, weight and pictures. Every row opens its own screen.
struct StatusSection: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SectionHead("Status")
        VStack(alignment: .leading, spacing: 20) {
            week
            medal
            weight
            pictures
        }
    }

    private var week: some View {
        let goal = app.app.weekGoal
        let done = app.day.weekDone
        let paused = app.app.isOnBreak(on: app.today)
        return StatusRow(
            tile: .icon("calendar"), title: "This week", note: paused ? "Your week goal is paused" : done >= goal ? "Week goal hit" : "\(goal - done) more to your week goal",
            value: "\(done) of \(goal)", share: paused ? nil : Double(done) / Double(max(goal, 1))
        ) {
            app.open(.week)
        }
        .accessibilityIdentifier("status-week")
    }

    @ViewBuilder private var medal: some View {
        if let next = MedalProgress.nearest(app.app.medals), let step = next.next {
            StatusRow(tile: .icon("trophy"), title: "Next medal", note: next.track.medal(step, app.unit), value: "\(next.gap(app.unit)) to go", share: next.share) {
                app.open(.medals)
            }
            .accessibilityIdentifier("status-medals")
        }
    }

    private var weight: some View {
        let food = app.app.food
        let last = food.weighIns.last
        return StatusRow(
            tile: .icon("scale"), title: "Weight", note: last == nil ? "Add one whenever you like" : String(FoodWords.weekChange(food, unit: app.unit).dropLast()),
            value: last.map { BodyWords.full($0.weightKg, app.unit) }
        ) {
            app.open(.weights)
        }
        .accessibilityIdentifier("status-weight")
    }

    private var pictures: some View {
        let count = app.pictures.all.count
        return StatusRow(tile: .icon("camera"), title: "Progress pictures", note: PictureWords.last(app), value: count == 0 ? nil : Copy.grouped(count)) {
            app.open(.pictures)
        }
        .accessibilityIdentifier("status-pictures")
    }
}

/// One thing that is being kept track of: what it is, where it stands, and a bar when there is an end to reach.
private struct StatusRow: View {
    let tile: RowTile.Content
    let title: String
    let note: String
    let value: String?
    var share: Double?
    let act: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: act) {
            HStack(spacing: 14) {
                if typeSize < .accessibility3 {
                    RowTile(content: tile)
                }
                VStack(alignment: .leading, spacing: 2) {
                    // Beside the title while both fit whole, under it when they do not.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            head.fixedSize()
                            Spacer(minLength: 0)
                            amount.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            head
                            amount
                        }
                    }
                    Text(note)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                    if let share {
                        AmountBar(amount: share, accent: true)
                            .padding(.top, 8)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                RowChevron()
            }
            .frame(minHeight: 60)
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .combine)
    }

    private var head: some View {
        Text(title)
            .type(.bodyStrong)
    }

    @ViewBuilder private var amount: some View {
        if let value {
            Text(value)
                .font(.custom(FontName.display, size: 16, relativeTo: .body))
                .monospacedDigit()
        }
    }
}
