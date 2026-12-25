import SwiftUI
import TempoCore

/// A medal with its number on it, such as the 100 of a 100 kg squat.
struct StepMedal: View {
    let text: String
    var earned = true
    var size: CGFloat = 60
    @Environment(\.palette) private var palette

    var body: some View {
        Text(text)
            .font(.custom(FontName.displayBold, fixedSize: size * (text.count > 3 ? 0.27 : 0.33)))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, size * 0.1)
            .foregroundStyle(earned ? palette.onAccent : palette.muted)
            .frame(width: size, height: size)
            .background(earned ? palette.accent : palette.surface2, in: .circle)
            .accessibilityHidden(true)
    }
}

/// The newest medals and milestones together; the next milestones to earn fill the gaps.
struct MedalRow: View {
    @Environment(AppModel.self) private var app

    private enum Item: Hashable {
        case milestone(Milestone)
        case step(MedalTrack, Double)
    }

    var body: some View {
        let first = Milestone.allCases.filter { app.app.milestones[$0] == nil }.map(Item.milestone)
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array((newest + first).prefix(3)), id: \.self) { item in
                switch item {
                case .milestone(let milestone):
                    let earned = app.app.milestones[milestone] != nil
                    MedalButton(title: milestone.title, earned: earned) {
                        app.sheet = .milestone(milestone)
                    } medal: {
                        Medal(icon: milestone.icon, earned: earned, size: 72)
                    }
                case .step(let track, let step):
                    MedalButton(title: track.medal(step, app.unit), earned: true) {
                        app.sheet = .medal(track)
                    } medal: {
                        StepMedal(text: track.mark(step), size: 72)
                    }
                }
            }
        }
    }

    private var newest: [Item] {
        let milestones = app.app.milestones.map { (day: $0.value, order: 1, name: $0.key.rawValue, item: Item.milestone($0.key)) }
        let steps = app.app.medals.compactMap { medal in
            medal.latest.flatMap { step in
                medal.days.last.map { (day: $0, order: 0, name: medal.track.rawValue, item: Item.step(medal.track, step)) }
            }
        }
        return (milestones + steps).sorted { ($1.day, $0.order, $0.name) < ($0.day, $1.order, $1.name) }.prefix(3).map(\.item)
    }
}

private struct MedalButton<Mark: View>: View {
    let title: String
    let earned: Bool
    let act: () -> Void
    @ViewBuilder let medal: Mark
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: act) {
            VStack(spacing: 10) {
                medal
                Text(title)
                    .type(.caption)
                    .foregroundStyle(earned ? palette.text : palette.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityLabel(title)
        .accessibilityValue(earned ? "Earned" : "Not yet")
    }
}

/// Every medal: the ladders of weight first, then the one-time milestones.
struct MedalsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            ScreenTitle("Medals", note: "For the weight you lift and for keeping at it.")
            VStack(alignment: .leading, spacing: 26) {
                ForEach(app.app.medals) { medal in
                    Button {
                        app.sheet = .medal(medal.track)
                    } label: {
                        TrackRow(medal: medal)
                    }
                    .buttonStyle(.press)
                    .accessibilityIdentifier("medal-\(medal.track.rawValue)")
                }
            }
            .padding(.top, 32)
            SectionHead("Milestones")
            milestones
        }
    }

    private var milestones: some View {
        let earned = app.app.milestones
        let all = Milestone.allCases.sorted { a, b in
            switch (earned[a], earned[b]) {
            case (let x?, let y?):
                return x < y
            case (_?, nil):
                return true
            default:
                return false
            }
        }
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: typeSize < .accessibility1 ? 2 : 1), spacing: 28) {
            ForEach(all, id: \.self) { milestone in
                Button {
                    app.sheet = .milestone(milestone)
                } label: {
                    VStack(spacing: 10) {
                        Medal(icon: milestone.icon, earned: earned[milestone] != nil)
                        VStack(spacing: 3) {
                            Text(milestone.title)
                                .type(.smallStrong)
                            Text(earned[milestone].map { Copy.listed($0, today: app.today) } ?? milestone.left(in: app.app))
                                .type(.caption)
                                .foregroundStyle(palette.muted)
                        }
                        .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.press)
            }
        }
    }
}

/// One ladder: the medal held now, and how far the next one is.
private struct TrackRow: View {
    let medal: MedalProgress
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            StepMedal(text: medal.track.mark(medal.latest ?? medal.next ?? 0), earned: medal.latest != nil, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(medal.track.title)
                    .type(.bodyStrong)
                Text(medal.ahead(app.unit))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                if medal.next != nil {
                    AmountBar(amount: medal.share, accent: true)
                        .padding(.top, 9)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            RowChevron()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// One ladder in full, with the day each step was earned.
struct MedalSheet: View {
    let track: MedalTrack
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        SheetBody(nil) {
            if let medal = app.app.medals.first(where: { $0.track == track }) {
                StepMedal(text: track.mark(medal.latest ?? medal.next ?? 0), earned: medal.latest != nil, size: 92)
                    .padding(.top, 8)
                Heading(medal.latest.map { track.medal($0, app.unit) } ?? track.title, .title)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 22)
                Text(track.how)
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                if medal.next != nil {
                    AmountBar(amount: medal.share, accent: true)
                        .padding(.top, 26)
                }
                Text(medal.ahead(app.unit))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 10)
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: typeSize < .accessibility1 ? 4 : 2), spacing: 18
                ) {
                    ForEach(Array(medal.steps.enumerated()), id: \.offset) { index, step in
                        let day = medal.days.indices.contains(index) ? medal.days[index] : nil
                        VStack(spacing: 7) {
                            StepMedal(text: track.mark(step), earned: day != nil, size: 56)
                            Text(day.map(date) ?? "Not yet")
                                .type(.caption)
                                .foregroundStyle(palette.muted)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(track.medal(step, app.unit))
                        .accessibilityValue(day.map { "Earned \(Copy.long($0))" } ?? "Not yet")
                    }
                }
                .padding(.top, 30)
            }
            TButton("Done", fill: true) {
                app.sheet = nil
            }
            .padding(.top, 30)
        }
    }

    private func date(_ day: LocalDay) -> String {
        day.ymd.year == app.today.ymd.year ? Copy.short(day) : "\(Copy.month(day).prefix(3)) \(day.ymd.year)"
    }
}
