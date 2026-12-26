import SwiftUI
import TempoCore

/// The weights an exercise's machine can be set to: read off a photo where that is possible, or filled in by hand.
struct MachineSheet: View {
    let slug: String
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var unit = WeightUnit.kg
    @State private var even = true
    @State private var lowest = ""
    @State private var highest = ""
    @State private var step = ""
    @State private var list = ""
    @State private var addOn = ""
    /// What a photo said about how well it could be read.
    @State private var doubt = false

    var body: some View {
        SheetBody("Weights on the machine", note: app.catalogue[slug]?.name) {
            Text("The dial and the plus and minus will stop on these weights only, every time you do this exercise.")
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 14)
            #if FOOD_AI
            MachinePhotoSection(slug: slug)
                .padding(.top, 20)
            #endif
            if doubt {
                Text("Some numbers in the photo were hard to read. Check them against the machine.")
                    .type(.small)
                    .foregroundStyle(palette.accent)
                    .padding(.top, 20)
            }
            FieldLabel("Marked in")
            ChipFlow(options: WeightUnit.allCases.map { ($0, $0.rawValue) }) { $0 == unit } pick: { unit = $0 }
            FieldLabel("The weights")
            ChipFlow(options: [(true, "Same gap"), (false, "Different gaps")]) { $0 == even } pick: { turn(even: $0) }
            Group {
                if even {
                    // In one row, so the keyboard hides none of them.
                    SideBySide(spacing: 8) {
                        field("Lightest", $lowest, "machine-lowest")
                        field("Heaviest", $highest, "machine-highest")
                        field("Gap", $step, "machine-step")
                    }
                } else {
                    TField("7 12 19 26", text: $list, keyboard: .numbersAndPunctuation, unit: unit.rawValue)
                        .accessibilityLabel("Every weight, with spaces between")
                        .accessibilityIdentifier("machine-list")
                }
            }
            .padding(.top, 10)
            FieldLabel("Small extra weight, if it has one")
            TField("None", text: $addOn, keyboard: .decimalPad, unit: unit.rawValue)
                .accessibilityLabel("Small extra weight")
                .accessibilityIdentifier("machine-addon")
            if let machine {
                Text(machine.line)
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 14)
            }
            TButton("Use these weights", fill: true) {
                if let machine {
                    save(machine)
                }
            }
            .disabled(machine == nil)
            .accessibilityIdentifier("machine-save")
            .padding(.top, 20)
            if app.app.prefs[slug]?.machine != nil {
                TButton("Forget this machine", kind: .ghost, fill: true) {
                    save(nil)
                }
                .accessibilityIdentifier("machine-forget")
                .padding(.top, 10)
            }
        }
        .onAppear(perform: fill)
    }

    private func field(_ name: String, _ text: Binding<String>, _ id: String) -> some View {
        TField(name, text: text, keyboard: .decimalPad)
            .accessibilityLabel("\(name), \(unit.rawValue)")
            .accessibilityIdentifier(id)
    }

    /// What is filled in, once it makes sense.
    private var machine: Machine? {
        let extra = Copy.parse(addOn)
        guard addOn.isEmpty || extra != nil else {
            return nil
        }
        if even {
            guard let lowest = Copy.parse(lowest), let highest = Copy.parse(highest), let step = Copy.parse(step) else {
                return nil
            }
            return Machine(unit: unit, lowest: lowest, highest: highest, step: step, addOn: extra)
        }
        let words = list.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == ";" }).map(String.init)
        let weights = words.compactMap(Copy.parse)
        return weights.count == words.count ? Machine(unit: unit, weights: weights, addOn: extra) : nil
    }

    /// The other way of writing down the same weights.
    private func turn(even next: Bool) {
        guard next != even else {
            return
        }
        if let machine {
            if next {
                fill(even: machine)
            } else {
                list = machine.weights.map(Copy.number).joined(separator: " ")
            }
        }
        even = next
    }

    /// Weights with uneven gaps leave the gap empty, so turning back does not flatten them.
    private func fill(even machine: Machine) {
        lowest = Copy.number(machine.weights[0])
        highest = Copy.number(machine.weights[machine.weights.count - 1])
        step = machine.evenStep.map(Copy.number) ?? ""
    }

    /// Opens on what the photo said, then on what is in use, then empty.
    private func fill() {
        unit = app.unit
        var known = app.app.prefs[slug]?.machine
        #if FOOD_AI
        if case .found(let machine, let sure) = app.machines.reads[slug] {
            known = machine
            doubt = !sure
        }
        #endif
        guard let known else {
            return
        }
        unit = known.unit
        addOn = known.addOnText ?? ""
        list = known.weights.map(Copy.number).joined(separator: " ")
        fill(even: known)
        even = known.evenStep != nil
    }

    private func save(_ machine: Machine?) {
        app.setMachine(machine, for: slug)
        #if FOOD_AI
        app.machines.putAway(slug)
        #endif
        app.sheet = nil
        app.show(Toast(icon: "check", title: machine == nil ? "Back to the usual steps" : "Weights set", note: machine?.line))
    }
}

#if FOOD_AI
/// The quick way: one photo, read while the person carries on.
private struct MachinePhotoSection: View {
    let slug: String
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @AppStorage(MachineConsent.key) private var allowed = false
    @State private var open = false

    /// Plate numbers are small, so this is larger than a photo of a plate of food.
    private let width = 1400
    private let quality = 0.7

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !open {
                TButton("Read them from a photo", icon: "camera", fill: true) {
                    open = true
                }
                .accessibilityIdentifier("machine-photo")
            } else if !allowed {
                MachineConsent { yes in
                    allowed = yes
                    open = yes
                }
            } else {
                Text("Get the whole stack in, close enough to read the numbers. Leave people out of it.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                PhotoChoice(width: width, quality: quality) { photo in
                    app.readMachine(photo.jpeg, for: slug)
                    app.sheet = nil
                    app.show(Toast(icon: "camera", title: "Reading your machine", note: "Carry on. It takes a few seconds."))
                }
            }
            if open && allowed {
                SettingToggle(title: "Claude reads photos of my machines", note: "Only when you take one.", isOn: $allowed)
                    .accessibilityIdentifier("machine-toggle")
            }
        }
        .onChange(of: allowed) {
            // A photo still waiting for signal must not go out after a no.
            if !allowed {
                app.machines.putAllAway()
            }
        }
    }
}

/// Says who reads the photo and waits for a clear yes. A yes for food photos does not count for these.
struct MachineConsent: View {
    nonisolated static let key = "machine-reads-allowed"
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ConsentFact("Your photo goes to Claude, made by Anthropic. It reads the weights printed on the machine.")
            ConsentFact("Tempo does not keep the photo, on this phone or on its server, and Anthropic does not train on it.")
            VStack(spacing: 10) {
                TButton("OK, go ahead", fill: true) {
                    answer(true)
                }
                .accessibilityIdentifier("machine-yes")
                TButton("Not now, I'll fill it in", kind: .ghost, fill: true) {
                    answer(false)
                }
                .accessibilityIdentifier("machine-no")
            }
            .padding(.top, 8)
        }
    }
}
#endif
