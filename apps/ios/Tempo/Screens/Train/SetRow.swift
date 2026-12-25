import SwiftUI
import TempoCore

/// One set: its number, weight, reps and tick. Holds show seconds and a play button.
struct SetRow: View, Equatable {
    let set: DraftSet
    let at: SetPosition
    let isNext: Bool
    let traits: MoveTraits?
    let previousBest: Double?
    let unit: WeightUnit
    let rating: Bool
    let running: Bool
    /// Its numbers are on the dials.
    let dialled: Bool
    let model: WorkoutModel
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm

    nonisolated static func == (a: SetRow, b: SetRow) -> Bool {
        a.set == b.set && a.at == b.at && a.isNext == b.isNext && a.traits == b.traits && a.previousBest == b.previousBest
            && a.unit == b.unit && a.rating == b.rating && a.running == b.running && a.dialled == b.dialled
    }

    private var hold: Bool { traits?.hold ?? false }
    private var weighted: Bool { (traits?.baseKg ?? 0) > 0 }
    private var isBest: Bool { !set.records.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("\(at.set + 1)")
                    .font(.custom(FontName.displayBold, size: 15, relativeTo: .body))
                    .foregroundStyle(isNext ? palette.text : palette.muted)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                if !hold {
                    weight
                }
                reps
                tick
            }
            if isBest {
                best
            }
            if rating && set.isDone {
                RpeMeter(value: set.rpe) { value in
                    model.rate(set.id, value)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else if set.isDone, let rpe = set.rpe {
                RpeBadge(rpe: rpe) {
                    model.openRating(set.id)
                }
            }
        }
        .animation(Motion.pick(Motion.base, calm: calm), value: rating)
        .animation(Motion.pick(Motion.base, calm: calm), value: set.isDone)
    }

    private var weight: some View {
        let body = !weighted && set.weightKg == 0
        return StepCell(
            value: body ? "BW" : unit.text(set.weightKg), unit: body ? "body" : unit.rawValue, label: "Set \(at.set + 1) weight",
            canMinus: set.weightKg > 0, bare: set.isDone, highlight: isBest, active: dialled
        ) {
            model.stepWeight(at, by: -1)
        } plus: {
            model.stepWeight(at, by: 1)
        } edit: {
            dial()
        }
    }

    private var reps: some View {
        StepCell(
            value: "\(set.reps)", unit: hold ? "seconds" : (set.reps == 1 ? "rep" : "reps"), label: "Set \(at.set + 1) \(hold ? "seconds" : "reps")",
            canMinus: set.reps > 1, bare: set.isDone, highlight: isBest && hold, active: dialled
        ) {
            model.stepReps(at, by: -1)
        } plus: {
            model.stepReps(at, by: 1)
        } edit: {
            dial()
        }
    }

    /// A logged set opens again from its check, and a running hold is left alone.
    private func dial() {
        if set.isDone {
            app.show(Toast(title: "This set is logged", note: "Tap its check to change it."))
        } else if !running {
            model.toggleDial(set.id)
        }
    }

    private var tick: some View {
        Button {
            if hold && !set.isDone {
                model.startHold(at)
            } else {
                model.tick(at)
            }
        } label: {
            Icon(symbol, size: 22)
                .foregroundStyle(tickColour)
                .frame(width: 54, height: 58)
                .background(set.isDone ? .clear : (isNext ? palette.accent : palette.surface), in: .rect(cornerRadius: Metrics.radius))
                .contentShape(.rect)
        }
        .buttonStyle(.press(0.92))
        .disabled(running)
        .accessibilityLabel(hold && !set.isDone ? "Start set \(at.set + 1)" : "Set \(at.set + 1) done")
        .accessibilityAddTraits(set.isDone ? .isSelected : [])
        .accessibilityIdentifier(isNext ? "next-tick" : "tick-\(at.block)-\(at.set)")
    }

    private var symbol: String {
        if set.isDone {
            return isBest ? "bolt" : "check"
        }
        return hold ? "play" : "check"
    }

    private var tickColour: Color {
        if set.isDone {
            return isBest ? palette.accent : palette.text
        }
        return isNext ? palette.onAccent : palette.muted
    }

    private var best: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(bestLine)
                .fontWeight(.semibold)
                .foregroundStyle(palette.accent)
            if let previousBest, set.records.contains(.weight), previousBest > 0 {
                Text("Before: \(unit.text(previousBest))")
                    .foregroundStyle(palette.text2)
            }
        }
        .type(.small)
        .padding(.leading, 26)
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }

    private var bestLine: String {
        if set.records.contains(.hold) {
            return "\(set.reps) seconds, your longest."
        }
        if set.records.contains(.weight) {
            return "\(unit.full(set.weightKg)) x \(set.reps), a new best."
        }
        if set.records.contains(.repsAtWeight) {
            return "\(Copy.count(set.reps, "rep")) at \(unit.full(set.weightKg)), your most."
        }
        if set.records.contains(.reps) {
            return "\(Copy.count(set.reps, "rep")), your most."
        }
        return "Your strongest set yet."
    }
}

/// The running hold: a large ring that empties, with the seconds inside.
struct HoldRing: View {
    let timer: HoldTimer
    let model: WorkoutModel
    @Environment(\.palette) private var palette
    @State private var amount = 1.0

    var body: some View {
        let end = timer.startedAt.addingTimeInterval(Double(timer.targetSeconds))
        VStack(spacing: 18) {
            Ring(amount: amount, width: 7, track: palette.surface2, fill: palette.accent)
                .frame(width: 190, height: 190)
                .overlay {
                    Text(timerInterval: timer.startedAt...end, countsDown: true)
                        .font(.custom(FontName.displayBold, size: 52, relativeTo: .largeTitle))
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                        .padding(18)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Hold running")
                .accessibilityValue(Text(timerInterval: timer.startedAt...end, countsDown: true))
            Text("Hold steady. Your phone tells you when to stop.")
                .type(.small)
                .foregroundStyle(palette.muted)
            HStack(spacing: 10) {
                TButton("Stop here", kind: .soft, small: true) {
                    model.stopHold()
                }
                TButton("Cancel", kind: .ghost, small: true) {
                    model.cancelHold()
                }
            }
        }
        .onAppear {
            let left = max(0, end.timeIntervalSinceNow)
            amount = left / Double(max(timer.targetSeconds, 1))
            withAnimation(.linear(duration: left)) {
                amount = 0
            }
        }
    }
}
