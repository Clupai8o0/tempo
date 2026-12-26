import SwiftUI

/// How hard a set was, in words people use.
enum Effort {
    static func word(_ rpe: Double) -> String {
        switch rpe {
        case 10...:
            return "Max"
        case 9.5..<10:
            return "Almost max"
        case 9..<9.5:
            return "Very hard"
        case 8..<9:
            return "Hard"
        case 7..<8:
            return "Solid"
        default:
            return "Easy"
        }
    }

    static func left(_ rpe: Double) -> String {
        switch rpe {
        case 10...:
            return "Nothing left"
        case 9.5..<10:
            return "Maybe 1 more"
        case 9..<9.5:
            return "1 more in the tank"
        case 8.5..<9:
            return "1 or 2 more"
        case 8..<8.5:
            return "2 more in the tank"
        case 7.5..<8:
            return "2 or 3 more"
        case 7..<7.5:
            return "3 more in the tank"
        case 6.5..<7:
            return "3 or 4 more"
        case 6..<6.5:
            return "4 or more left"
        default:
            return "Lots left"
        }
    }
}

/// Five rising bars from easy to max. Tap one, or slide sideways for the half steps in between.
struct RpeMeter: View {
    let value: Double?
    let pick: (Double?) -> Void
    @Environment(\.palette) private var palette
    @State private var live: Double?

    var body: some View {
        let shown = live ?? value
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(shown.map(Effort.word) ?? "How hard was that?")
                    .type(.bodyStrong)
                Text(shown.map(Effort.left) ?? "")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                Spacer(minLength: 0)
                Button(value == nil ? "Skip" : "Clear") {
                    pick(nil)
                }
                .type(.small)
                .foregroundStyle(palette.muted)
                .frame(minWidth: Metrics.tap, minHeight: 32, alignment: .trailing)
            }
            GeometryReader { proxy in
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(0..<5, id: \.self) { index in
                        bar(index, shown: shown)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .contentShape(.rect)
                .gesture(SidewaysDrag { x, _ in
                    show(Self.value(at: x, width: proxy.size.width, halves: true))
                } ended: { speed in
                    let chosen = live
                    live = nil
                    // No speed means the system took the drag away, so nothing was chosen.
                    if speed != nil, let chosen {
                        pick(chosen)
                    }
                })
                .onTapGesture { point in
                    Haptics.tick()
                    pick(Self.value(at: point.x, width: proxy.size.width, halves: false))
                }
            }
            .frame(height: 64)
        }
        .padding(16)
        .background(palette.surface, in: .rect(cornerRadius: Metrics.radius))
        .padding(.leading, 26)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("How hard was that?")
        .accessibilityValue(value.map { "\(Copy.number($0)), \(Effort.word($0)), \(Effort.left($0))" } ?? "Not rated")
        .accessibilityAdjustableAction { direction in
            let now = value ?? 7.5
            pick(min(10, max(6, now + (direction == .increment ? 0.5 : -0.5))))
        }
        .accessibilityAction(named: "Skip rating") {
            pick(nil)
        }
        .accessibilityIdentifier("effort")
    }

    /// Bar 0 stands for 6 and bar 4 for 10; a half step fills half a bar.
    private func bar(_ index: Int, shown: Double?) -> some View {
        let top = Double(6 + index)
        let filled = shown.map { min(1, max(0, $0 - top + 1)) } ?? 0
        return RoundedRectangle(cornerRadius: 8)
            .fill(palette.surface3)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(palette.accent)
                        .frame(width: proxy.size.width * filled)
                }
            }
            .clipShape(.rect(cornerRadius: 8))
            .frame(height: 24 + CGFloat(index) * 10)
            .frame(maxWidth: .infinity)
    }

    private func show(_ next: Double) {
        if next != live {
            live = next
            Haptics.tick()
        }
    }

    /// A tap lands on a bar's whole number. A slide also stops at the halves, on the left part of each bar.
    static func value(at x: CGFloat, width: CGFloat, halves: Bool) -> Double {
        let position = max(0, min(4.999, x / max(width, 1) * 5))
        let index = position.rounded(.down)
        let half = halves && position - index < 0.4 && index > 0 ? 0.5 : 0
        return 6 + Double(index) - half
    }
}

/// The rating once given: "RPE 8, hard". A tap opens the bars again.
struct RpeBadge: View {
    let rpe: Double
    let open: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: open) {
            Text("RPE \(Copy.number(rpe)), \(Effort.word(rpe).lowercased())")
                .type(.caption)
                .foregroundStyle(palette.text2)
                .padding(.horizontal, 12)
                .frame(minHeight: 28)
                .background(palette.surface, in: .capsule)
                .padding(.vertical, 4)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .padding(.leading, 26)
        .accessibilityHint("Changes the rating")
    }
}
