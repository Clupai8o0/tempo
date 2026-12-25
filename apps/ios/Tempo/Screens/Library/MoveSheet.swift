import SwiftUI
import TempoCore

/// One exercise: the drawing, how it's done, your best, and what fits instead.
struct MoveSheet: View {
    /// What the sheet was opened for decides its button.
    enum Purpose: Hashable {
        case library, preview, workout(block: Int)
    }

    let slug: String
    let purpose: Purpose
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        if let move = app.catalogue[slug] {
            SheetBody(nil) {
                Thumb(slug: slug)
                    .frame(width: 148, height: 148)
                    .frame(maxWidth: .infinity)
                    .frame(height: 208)
                    .background(palette.surface2, in: .rect(cornerRadius: Metrics.radius))
                Heading(move.name, .title)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                if move.short != nil {
                    Text("In full: \(move.fullName)")
                        .type(.small)
                        .foregroundStyle(palette.text2)
                        .padding(.top, 8)
                }
                Text(about(move))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 8)
                cues(move)
                if let lift = app.app.lifts[slug], let best = BestWords.best(lift.record, move: move, unit: app.unit) {
                    Text("Your best: \(best)")
                        .font(.custom(FontName.mono, size: 15, relativeTo: .body))
                        .foregroundStyle(palette.text2)
                        .padding(.top, 26)
                    if purpose == .library {
                        LinkButton("See every session") {
                            app.sheet = nil
                            app.open(.lift(slug))
                        }
                    }
                }
                action(move)
                if purpose == .library {
                    swaps
                    if app.app.customMoves.contains(where: { $0.slug == slug }) {
                        TButton("Delete this exercise", kind: .danger, fill: true) {
                            delete(move)
                        }
                        .padding(.top, 28)
                    }
                }
            }
        }
    }

    private func about(_ move: Move) -> String {
        var parts = [move.muscle.isEmpty ? move.equipment : "\(move.muscle). \(move.equipment)."]
        if move.seated {
            parts.append("Seated friendly.")
        }
        if let kit = app.person?.kit, !move.fits(kit: kit) {
            parts.append("Needs other kit.")
        }
        return parts.joined(separator: " ")
    }

    @ViewBuilder private func cues(_ move: Move) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(move.cues.enumerated()), id: \.offset) { index, cue in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("\(index + 1)")
                        .font(.custom(FontName.displayBold, size: 16, relativeTo: .body))
                        .foregroundStyle(palette.muted)
                        .frame(width: 32, alignment: .leading)
                    Text(cue)
                        .type(.body)
                }
                .accessibilityElement(children: .combine)
            }
            if move.cues.isEmpty {
                Text(move.isCustom ? "Your own exercise." : "No cues yet.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
            }
        }
        .padding(.top, 22)
    }

    @ViewBuilder private func action(_ move: Move) -> some View {
        switch purpose {
        case .preview:
            EmptyView()
        case .workout(let block):
            TButton("Swap for something else", kind: .soft, fill: true) {
                app.sheet = .swap(block: block)
            }
            .padding(.top, 28)
        case .library:
            let inPlace = app.workout?.open.slugs.contains(slug) ?? app.day.session.lines.contains { $0.exercise == slug }
            TButton(inPlace ? "On today's list" : app.workout == nil ? "Add to today" : "Add to this workout", kind: inPlace ? .soft : .accent, fill: true) {
                add(move)
            }
            .disabled(inPlace)
            .accessibilityIdentifier("add-today")
            .padding(.top, 28)
        }
    }

    @ViewBuilder private var swaps: some View {
        let options = Picks.swaps(for: slug, kit: app.person?.kit ?? [], area: app.app.hurt?.area, limit: 4, in: app.catalogue)
        if !options.isEmpty {
            SectionHead("Swaps that fit")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(options, id: \.self) { option in
                    if let other = app.catalogue[option] {
                        Button {
                            app.sheet = .move(option, .library)
                        } label: {
                            Row(tile: .thumb(option), title: other.name, note: MoveWords.line(other))
                        }
                        .buttonStyle(.press)
                    }
                }
            }
        }
    }

    private func add(_ move: Move) {
        Haptics.tap()
        app.sheet = nil
        if let workout = app.workout {
            Task {
                if await workout.add(slug) {
                    app.show(Toast(title: "\(move.name) added", note: "It's at the end of this workout.", actionTitle: "Open")) {
                        app.openTraining()
                    }
                }
            }
        } else {
            app.addExtraMove(slug)
            app.show(Toast(title: "\(move.name) added", note: "It's on today's list.", actionTitle: "Undo")) {
                app.removeExtraMove(slug)
            }
        }
    }

    private func delete(_ move: Move) {
        app.sheet = nil
        app.change { try await $0.deleteCustomMove(slug: move.slug, now: Date()) }
        app.show(Toast(icon: "trash", title: "\(move.name) deleted", note: "Plans and sets that use it keep it."))
    }
}

/// A person's best with one move, in words.
enum BestWords {
    /// "82.5 kg x 5", "12 reps", "60 s"
    static func best(_ record: LiftRecord, move: Move, unit: WeightUnit) -> String? {
        guard record.count > 0 else {
            return nil
        }
        if move.hold {
            return record.longestHoldSeconds > 0 ? "\(record.longestHoldSeconds) s" : nil
        }
        if move.baseKg > 0, !move.assisted, let top = record.repsAtWeight.last, top.weightKg > 0 {
            return "\(unit.full(top.weightKg)) x \(top.reps)"
        }
        return record.mostReps > 0 ? Copy.count(record.mostReps, "rep") : nil
    }
}
