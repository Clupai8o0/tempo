import SwiftUI
import TempoCore

/// The rest clock: a ring that empties, the time, what is next, and two buttons. Sliding along it changes the time.
struct RestPill: View {
    let rest: WorkoutModel.Rest
    let next: String?
    let model: WorkoutModel
    @Environment(\.palette) private var palette
    @State private var amount = 1.0
    /// Seconds the running slide would add or take away.
    @State private var change: Int?

    var body: some View {
        HStack(spacing: 2) {
            Ring(amount: amount, width: 4, track: palette.bg.opacity(0.18), fill: palette.bg)
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            Text(timerInterval: min(rest.start, rest.end)...rest.end, countsDown: true)
                .font(.custom(FontName.mono, size: 17, relativeTo: .body))
                .monospacedDigit()
                .lineLimit(1)
                .frame(minWidth: 52)
                .fixedSize()
                .padding(.leading, 6)
                .accessibilityLabel("Rest left")
                .accessibilityValue(Text(timerInterval: min(rest.start, rest.end)...rest.end, countsDown: true))
            if let change {
                Text(slideText(change))
                    .type(.smallStrong)
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.leading, 6)
            } else if let next {
                VStack(alignment: .leading, spacing: 1) {
                    Text(next)
                        .type(.smallStrong)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("next set")
                        .type(.caption)
                        .opacity(0.7)
                }
                .padding(.leading, 6)
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 4)
            button("+15s", label: "15 more seconds") {
                model.addRest()
            }
            button("Skip", label: "Skip the rest") {
                Haptics.tap()
                model.endRest()
            }
        }
        .padding(6)
        .padding(.trailing, 4)
        .foregroundStyle(palette.bg)
        .background(palette.text, in: .capsule)
        .contentShape(.capsule)
        .gesture(SidewaysDrag { _, moved in
            slide(moved)
        } ended: { speed in
            let seconds = change ?? 0
            change = nil
            if speed != nil {
                model.addRest(seconds)
            }
        })
        .padding(.horizontal, Metrics.gutter + 12)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityIdentifier("rest")
        .onAppear {
            let left = max(0, rest.end.timeIntervalSinceNow)
            amount = left / max(rest.total, 1)
            withAnimation(.linear(duration: left)) {
                amount = 0
            }
        }
    }

    private func slide(_ moved: CGFloat) {
        let seconds = RestSlide.seconds(moved: moved, left: rest.end.timeIntervalSinceNow)
        if seconds != change {
            change = seconds
            Haptics.tick()
        }
    }

    private func slideText(_ seconds: Int) -> String {
        if Double(seconds) <= -rest.end.timeIntervalSinceNow {
            return "Skip"
        }
        return seconds > 0 ? "+\(seconds)s" : "\(seconds)s"
    }

    private func button(_ title: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .type(.smallStrong)
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(minHeight: Metrics.tap)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}
