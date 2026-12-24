import SwiftUI
import UIKit

/// The prototype's easings and durations.
enum Motion {
    static let fast = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.14)
    static let base = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.22)
    static let slow = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.32)
    static let inOut = Animation.timingCurve(0.77, 0, 0.175, 1, duration: 0.32)
    static let drawer = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.46)
    /// Calm motion: over before it can be seen moving.
    static let calm = Animation.linear(duration: 0.001)

    static func pick(_ animation: Animation, calm isCalm: Bool) -> Animation {
        isCalm ? calm : animation
    }
}

/// One shared set of haptic generators, kept ready so a tap answers at once.
@MainActor
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let select = UISelectionFeedbackGenerator()
    private static let notice = UINotificationFeedbackGenerator()

    /// Warms the generators up; call when a workout opens.
    static func prepare() {
        light.prepare()
        medium.prepare()
        select.prepare()
    }

    /// A stepper or a chip moved.
    static func tick() {
        select.selectionChanged()
        select.prepare()
    }

    /// A set was ticked, a meal saved.
    static func done() {
        medium.impactOccurred()
        medium.prepare()
    }

    static func tap() {
        light.impactOccurred()
        light.prepare()
    }

    /// A new best, the end of a rest, a finished session.
    static func success() {
        notice.notificationOccurred(.success)
    }
}

/// Content that fades up into place when its screen opens, a beat apart by `index`.
private struct RiseModifier: ViewModifier {
    let index: Int
    @Environment(\.calm) private var calm
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || calm ? 0 : 14)
            .onAppear {
                guard !shown else {
                    return
                }
                let ease = Animation.timingCurve(0.23, 1, 0.32, 1, duration: calm ? 0.16 : 0.38)
                withAnimation(ease.delay(calm ? 0 : Double(index) * 0.045)) {
                    shown = true
                }
            }
    }
}

extension View {
    func rise(_ index: Int = 0) -> some View {
        modifier(RiseModifier(index: index))
    }
}

/// The prototype's press: a quick, small scale-down. Calm motion dims instead.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.calm) private var calm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed && !calm ? scale : 1)
            .opacity(configuration.isPressed && calm ? 0.7 : 1)
            .animation(Motion.pick(Motion.fast, calm: calm), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressStyle {
    static var press: PressStyle { PressStyle() }
    static func press(_ scale: CGFloat) -> PressStyle { PressStyle(scale: scale) }
}
