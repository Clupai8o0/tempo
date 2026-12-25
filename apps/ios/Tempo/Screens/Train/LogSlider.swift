import SwiftUI
import TempoCore

/// Slide the knob across to log the next set. It sits under the thumb and cannot go off by accident in a pocket.
struct LogSlider: View {
    let title: String
    /// Whose set it is, for when the list is scrolled somewhere else.
    var note: String?
    /// What VoiceOver says; its double tap logs without a slide.
    let spoken: String
    var icon = "check"
    let log: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm
    @State private var moved: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var past = false
    /// A new slide can start while the last one is still springing back; that spring must not pull the knob away.
    @State private var dragging = false

    private static let knob: CGFloat = 52
    private static let inset: CGFloat = 4

    /// How far the knob can go.
    private var length: CGFloat { max(0, width - Self.knob - Self.inset * 2) }

    var body: some View {
        Capsule()
            .fill(palette.surface3)
            .frame(height: Self.knob + Self.inset * 2)
            .overlay {
                VStack(spacing: 1) {
                    Text(title)
                        .type(.bodyStrong)
                    if let note {
                        Text(note)
                            .type(.caption)
                            .foregroundStyle(palette.text2)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.leading, Self.knob + 16)
                .padding(.trailing, 20)
                .opacity(1 - Double(moved / max(length, 1)) * 1.6)
            }
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(palette.accent)
                    .frame(width: Self.knob + moved)
                    .overlay(alignment: .trailing) {
                        Icon(icon, size: 24)
                            .foregroundStyle(palette.onAccent)
                            .frame(width: Self.knob, height: Self.knob)
                    }
                    .padding(Self.inset)
            }
            .contentShape(.capsule)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(SidewaysDrag { _, distance in
                follow(distance)
            } ended: { speed in
                release(speed)
            })
            .onTapGesture(perform: nudge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, log)
            .accessibilityIdentifier("log-slide")
    }

    private func follow(_ distance: CGFloat) {
        dragging = true
        moved = min(max(distance, 0), length)
        let now = SlideToLog.logs(moved: moved, speed: 0, length: length)
        if now != past {
            past = now
            Haptics.tick()
        }
    }

    /// A drag the system took away has no speed, and never logs.
    private func release(_ speed: CGFloat?) {
        past = false
        dragging = false
        guard let speed, SlideToLog.logs(moved: moved, speed: speed, length: length) else {
            springBack()
            return
        }
        withAnimation(Motion.pick(Motion.fast, calm: calm)) {
            moved = length
        } completion: {
            springBack()
        }
        log()
    }

    /// A tap shows which way it goes.
    private func nudge() {
        Haptics.tap()
        guard !calm else {
            return
        }
        withAnimation(Motion.fast) {
            moved = min(44, length)
        } completion: {
            springBack()
        }
    }

    private func springBack() {
        guard !dragging else {
            return
        }
        withAnimation(Motion.pick(Motion.base, calm: calm)) {
            moved = 0
        }
    }
}
