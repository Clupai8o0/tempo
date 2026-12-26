import SwiftUI
import TempoCore

/// An exercise the library does not have. It works like any other in swaps, plans and records.
struct NewMoveSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var name = ""
    @State private var hold = false
    @State private var muscle = "Legs"
    @State private var equipment = "Bodyweight"
    @State private var seated = false
    @State private var saving = false

    private static let equipments: [(value: String, title: String)] = [
        ("Bodyweight", "Bodyweight"), ("Dumbbell", "Dumbbell"), ("Barbell", "Barbell"), ("Kettlebell", "Kettlebell"),
        ("Cable", "Cable"), ("Machine", "Machine"), ("Bands", "Band"), ("Other", "Other"),
    ]

    var body: some View {
        SheetBody("New exercise") {
            FieldLabel("Name")
            TField("Seated band face pull", text: $name)
                .textInputAutocapitalization(.sentences)
                .accessibilityIdentifier("move-name")
            FieldLabel("Logs as")
            ChipFlow(options: [(false, "Reps"), (true, "Time")]) { value in
                hold == value
            } pick: { value in
                hold = value
            }
            FieldLabel("Muscles")
            ChipFlow(options: DayModel.muscleOrder.map { ($0, $0) }) { value in
                muscle == value
            } pick: { value in
                muscle = value
            }
            FieldLabel("Equipment")
            ChipFlow(options: Self.equipments) { value in
                equipment == value
            } pick: { value in
                equipment = value
            }
            SettingToggle(title: "Seated friendly", isOn: $seated)
                .padding(.top, 16)
            TButton("Save", fill: true, action: save)
                .disabled(clean.isEmpty || saving)
                .accessibilityIdentifier("save-move")
                .padding(.top, 20)
        }
        .onAppear {
            seated = app.person?.kit.contains("Seated setup") ?? false
        }
    }

    private var clean: String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
    }

    /// Where the first session starts; after that it is what was lifted.
    private var startKg: Double {
        switch equipment {
        case "Barbell", "Machine":
            return 20
        case "Cable":
            return 10
        case "Kettlebell":
            return 8
        case "Dumbbell":
            return 4
        case "Other":
            return 5
        default:
            return 0
        }
    }

    private func save() {
        saving = true
        let turn = app.sheetTurn
        let move = Move(
            slug: "custom-new", name: clean, muscle: muscle, equipment: equipment, hold: hold,
            reps: hold ? 30 : 10, baseKg: hold ? 0 : startKg, seated: seated
        )
        Task {
            guard await app.change({ try await $0.saveCustomMove(move, now: Date()) }).value else {
                saving = false
                return
            }
            app.closeSheet(ifStill: turn)
            app.show(Toast(title: "Added to your library", note: "It shows up in swaps and plans too"))
        }
    }
}
