import SwiftUI
import TempoCore

/// A ruler to drag or flick. Each stop is one step and one small tick under the finger.
struct Dial: View {
    let value: Double
    let step: Double
    let bounds: ClosedRange<Double>
    /// The only numbers to stop on, for a machine. Nil is every step.
    let values: [Double]?
    let label: String
    let spoken: String
    let text: (Double) -> String
    /// The number as it is right now. `value` can be one frame behind a fast flick.
    let current: () -> Double
    let change: (Double) -> Void
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm
    @State private var scale: DialScale
    @State private var position: ScrollPosition
    /// The stop under the needle.
    @State private var stop = 0
    /// True while a finger, or the flick it left behind, moves the ruler. Only then does the ruler set the number.
    @State private var moving = false

    /// Reps move by one or two, so they get wide stops with every number written. Weights need the reach.
    private let roomy: Bool
    private var gap: CGFloat {
        if values != nil {
            return 46
        }
        return roomy ? 34 : 11
    }

    init(
        value: Double, step: Double, bounds: ClosedRange<Double>, values: [Double]? = nil, roomy: Bool = false, label: String, spoken: String,
        text: @escaping (Double) -> String, current: @escaping () -> Double, change: @escaping (Double) -> Void
    ) {
        self.value = value
        self.step = step
        self.bounds = bounds
        self.values = values
        self.roomy = roomy
        self.label = label
        self.spoken = spoken
        self.text = text
        self.current = current
        self.change = change
        _scale = State(initialValue: Self.scale(on: value, step: step, bounds: bounds, values: values))
        _position = State(initialValue: ScrollPosition())
    }

    /// A typed number can lie outside what the dial offers. It still opens on it.
    private static func scale(on value: Double, step: Double, bounds: ClosedRange<Double>, values: [Double]?) -> DialScale {
        if let values {
            return DialScale(start: value, values: values)
        }
        return DialScale(start: value, step: step, bounds: min(bounds.lowerBound, value)...max(bounds.upperBound, value))
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(scale.stops, id: \.self) { stop in
                        mark(stop)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(0, (proxy.size.width - gap) / 2), for: .scrollContent)
            .scrollPosition($position)
            .onAppear {
                position.scrollTo(x: offset(of: stop))
            }
            .scrollTargetBehavior(.viewAligned(limitBehavior: .never))
            .scrollIndicators(.hidden)
            .onScrollPhaseChange { _, phase, context in
                let was = moving
                moving = phase == .interacting || phase == .decelerating
                // The last bit of travel can be reported after the ruler has stopped.
                if was && !moving {
                    land(on: stop(at: context.geometry))
                } else if phase == .idle && stop(at: context.geometry) != stop {
                    // A flick outlived a number that was set somewhere else.
                    position.scrollTo(x: offset(of: stop))
                }
            }
            .onScrollGeometryChange(for: Int.self) { geometry in
                stop(at: geometry)
            } action: { _, next in
                if moving {
                    land(on: next)
                }
            }
        }
        .frame(height: 58)
        .mask {
            LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18), .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                startPoint: .leading, endPoint: .trailing
            )
        }
        .overlay(alignment: .top) {
            Capsule()
                .fill(palette.accent)
                .frame(width: 4, height: 34)
                .allowsHitTesting(false)
        }
        .onChange(of: value) {
            follow()
        }
        // Without this the ruler's off-screen part counts, and VoiceOver outlines a box wider than the phone.
        .contentShape(.accessibility, .rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken)
        .accessibilityAdjustableAction { direction in
            let next = stop + (direction == .increment ? 1 : -1)
            if scale.stops.contains(next) {
                change(scale.value(at: next))
            }
        }
    }

    private func mark(_ stop: Int) -> some View {
        let written = roomy || scale.isWritten(stop)
        return Capsule()
            .fill(written ? palette.text2 : palette.quietMark)
            .frame(width: 2, height: written ? 26 : 16)
            .frame(width: gap, height: 34)
            .overlay(alignment: .bottom) {
                if written {
                    Text(text(scale.value(at: stop)))
                        .type(.caption)
                        .foregroundStyle(palette.muted)
                        .fixedSize()
                        .offset(y: 20)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// By distance, not by id: scrolling to an id leaves the side margins out and stops short of the needle.
    private func offset(of stop: Int) -> CGFloat {
        CGFloat(stop - scale.stops.lowerBound) * gap
    }

    private func stop(at geometry: ScrollGeometry) -> Int {
        scale.stops.lowerBound + Int(((geometry.contentOffset.x + geometry.contentInsets.leading) / gap).rounded())
    }

    private func land(on next: Int) {
        guard next != stop, scale.stops.contains(next) else {
            return
        }
        stop = next
        Haptics.tick()
        change(scale.value(at: next))
    }

    /// The number was changed somewhere else: the ruler goes to it, or starts over from it when it is between two stops.
    private func follow() {
        let value = current()
        guard abs(scale.value(at: stop) - value) > 0.000_5 else {
            return
        }
        // What is left of a flick must not write over it.
        moving = false
        if let there = scale.stop(for: value) {
            stop = there
            withAnimation(Motion.pick(Motion.base, calm: calm)) {
                position.scrollTo(x: offset(of: there))
            }
        } else {
            scale = Self.scale(on: value, step: step, bounds: bounds, values: values)
            stop = 0
            position.scrollTo(x: offset(of: 0))
        }
    }
}

/// Both numbers of one set as rulers, over the slide that logs it. All of it within reach of one thumb.
struct DialPad: View {
    let set: DraftSet
    let at: SetPosition
    let sets: Int
    let move: Move?
    let last: SetFact?
    let unit: WeightUnit
    let step: Double
    let machine: Machine?
    let model: WorkoutModel
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @AccessibilityFocusState private var spoken: Bool

    private var hold: Bool { move?.hold ?? false }

    var body: some View {
        VStack(spacing: 14) {
            head
            if !hold {
                row(value: weightText, unit: weightUnit, name: "weight", field: .weight) {
                    Dial(
                        value: set.shown(in: unit), step: step, bounds: 0...unit.maxTyped, values: machine?.shown(in: unit), label: "Weight", spoken: weightText == "BW" ? "body weight" : "\(weightText) \(unit.rawValue)",
                        text: Copy.number, current: { live.shown(in: unit) }
                    ) { value in
                        model.dialWeight(set.id, to: value)
                    }
                    .id(machine)
                    .id(step)
                    .accessibilityIdentifier("dial-weight")
                }
            }
            row(value: "\(set.reps)", unit: hold ? "seconds" : (set.reps == 1 ? "rep" : "reps"), name: hold ? "seconds" : "reps", field: .reps) {
                Dial(
                    value: Double(set.reps), step: hold ? 5 : 1, bounds: hold ? 5...300 : 1...100, roomy: true, label: hold ? "Seconds" : "Reps",
                    spoken: "\(set.reps)", text: Copy.number, current: { Double(live.reps) }
                ) { value in
                    model.dialReps(set.id, to: value)
                }
                .accessibilityIdentifier(hold ? "dial-seconds" : "dial-reps")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .task {
            // VoiceOver cannot move to a header that is not on the screen yet.
            try? await Task.sleep(for: .milliseconds(150))
            spoken = true
        }
    }

    /// The set as the workout has it now.
    private var live: DraftSet { model.position(of: set.id).flatMap(model.set) ?? set }

    private var weightText: String {
        (move?.baseKg ?? 0) <= 0 && set.weightKg == 0 ? "BW" : unit.text(set.weightKg)
    }

    /// A machine marked in the other unit has its own number here too: that is the one to look for on the stack.
    private var weightUnit: String {
        if weightText == "BW" {
            return "body"
        }
        guard let machine, machine.unit != unit else {
            return unit.rawValue
        }
        let stop = machine.nearest(toKg: set.weightKg)
        guard abs(machine.kg(stop) - set.weightKg) < 0.01 else {
            return unit.rawValue
        }
        return "\(unit.rawValue), \(Copy.number(stop)) \(machine.unit.rawValue)"
    }

    private var head: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Set \(at.set + 1) of \(sets)")
                    .type(.bodyStrong)
                Text(move?.name ?? "Exercise")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityFocused($spoken)
            Spacer(minLength: 0)
            if let last, last.reps != set.reps || last.weightKg != set.weightKg {
                Button {
                    Haptics.tap()
                    model.copy(last, to: at)
                } label: {
                    Text("Last \(SetWords(move: move, unit: unit).one(last))")
                        .type(.smallStrong)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(minHeight: Metrics.tap)
                        .background(palette.surface2, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.press)
                .accessibilityLabel("Use last time, \(SetWords(move: move, unit: unit).one(last))")
                .accessibilityIdentifier("dial-last")
            }
            Button {
                model.closeDial()
            } label: {
                Icon("x", size: 20)
                    .frame(width: Metrics.tap, height: Metrics.tap)
                    .background(palette.surface2, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.press)
            .accessibilityLabel("Close the dials")
        }
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 12).onEnded { drag in
            if drag.predictedEndTranslation.height > 60 {
                model.closeDial()
            }
        })
    }

    private func row(value: String, unit: String, name: String, field: SetField, @ViewBuilder dial: () -> some View) -> some View {
        HStack(spacing: 8) {
            Button {
                app.sheet = .number(at, field)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(value)
                        .type(.stat)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(unit)
                        .type(.caption)
                        .foregroundStyle(palette.muted)
                }
                .frame(width: 84, alignment: .leading)
                .frame(minHeight: 58)
                .contentShape(.rect)
            }
            .buttonStyle(.press)
            .accessibilityLabel("Type the \(name)")
            .accessibilityValue("\(value) \(unit)")
            .accessibilityIdentifier("dial-type-\(name)")
            dial()
        }
    }
}
