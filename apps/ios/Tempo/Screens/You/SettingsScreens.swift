import CoreTransferable
import SwiftUI
import TempoCore
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var app = app
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            ScreenTitle("Settings")
            FieldLabel("Units")
            ChipFlow(options: [(WeightUnit.kg, "kg"), (.lb, "lb")]) { value in
                app.unit == value
            } pick: { value in
                app.updatePerson { $0.unit = value }
            }
            FieldLabel("Theme")
            ThemePicker(selected: Binding {
                app.palette.id
            } set: { theme in
                app.updatePerson { $0.theme = theme }
            })
            FieldLabel("Reading and motion")
            VStack(spacing: 4) {
                SettingToggle(title: "Large text", note: "On top of your phone's own text size", isOn: $app.comfort.largeText)
                SettingToggle(title: "Calm motion", note: "Fewer animations", isOn: $app.comfort.calm)
            }
            FieldLabel("While you train")
            VStack(spacing: 4) {
                SettingToggle(title: "Rest timer sound", isOn: $app.comfort.restSound)
                SettingToggle(title: "Tell me when rest is over", note: "A notification when the phone is locked", isOn: $app.comfort.restNotice)
                SettingToggle(title: "Ask how hard each set was", note: "Helps pick your next weight", isOn: Binding {
                    app.person?.askRpe ?? true
                } set: { ask in
                    app.updatePerson { $0.askRpe = ask }
                })
            }
            Text("Tempo \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 36)
        }
    }
}

struct ProfileScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var name = ""

    var body: some View {
        let person = app.person
        Page(bottom: 40) {
            BackBar {
                saveName()
                app.back()
            }
            ScreenTitle("Profile")
            FieldLabel("Picture")
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Avatar.choices, id: \.self) { choice in
                        let on = (person?.avatar ?? "initials") == choice
                        Button {
                            Haptics.tick()
                            app.updatePerson { $0.avatar = choice }
                        } label: {
                            Avatar(avatar: choice, name: name, size: 68)
                                .padding(4)
                                .overlay {
                                    Circle().strokeBorder(on ? palette.accent : .clear, lineWidth: 2.5)
                                }
                        }
                        .buttonStyle(.press)
                        .accessibilityLabel(Self.label(choice))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Metrics.gutter)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Metrics.gutter)
            FieldLabel("Name")
            TField("Your name", text: $name)
                .textContentType(.givenName)
                .submitLabel(.done)
                .onSubmit(saveName)
            FieldLabel("Pronouns")
            ChipFlow(options: Kit.pronouns.map { ($0, $0) } + [("", "Just my name")]) { value in
                (person?.pronouns ?? "") == value
            } pick: { value in
                app.updatePerson { $0.pronouns = value.isEmpty ? nil : value }
            }
            FieldLabel("Figures in the app")
            ChipFlow(options: [("like-me", "Like me"), ("mixed", "Everyone mixed")]) { value in
                person?.figures == value
            } pick: { value in
                app.updatePerson { $0.figures = value }
            }
            FieldLabel("Training for")
            GoalChoice(goal: Binding {
                TrainingGoal(rawValue: person?.trainGoal ?? "") ?? .stronger
            } set: { goal in
                app.updatePerson { $0.trainGoal = goal.rawValue }
            })
            FieldLabel("Where you train")
            ChipFlow(options: Kit.all.map { ($0, $0) }) { value in
                person?.kit.contains(value) ?? false
            } pick: { value in
                app.updatePerson { $0.kit = Kit.toggled(value, in: $0.kit) }
            }
        }
        .onAppear {
            name = person?.displayName ?? ""
        }
        .onDisappear(perform: saveName)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                saveName()
            }
        }
    }

    private func saveName() {
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !clean.isEmpty, let person = app.person, clean != person.displayName else {
            return
        }
        app.updatePerson { $0.displayName = clean }
    }

    private static func label(_ choice: String) -> String {
        switch choice {
        case "avatar_woman":
            return "A woman"
        case "avatar_man":
            return "A man"
        case "avatar_nb":
            return "A nonbinary person"
        case "avatar_older":
            return "An older person"
        default:
            return "Your initial"
        }
    }
}

struct DataScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(Profiles.self) private var profiles
    @Environment(\.palette) private var palette
    @State private var asksDelete = false
    @State private var picksFile = false

    var body: some View {
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            ScreenTitle("Your data", note: hasAccount
                ? "It lives on this phone. Your sessions and own moves are in your account too." : "It lives on this phone, not on our servers.")
            VStack(alignment: .leading, spacing: 14) {
                if let store = app.store {
                    ShareLink(item: ExportFile(store: store), preview: SharePreview("Tempo export")) {
                        Row(tile: .icon("download"), title: "Export everything", note: exportNote)
                    }
                    .buttonStyle(.press)
                }
                Button {
                    picksFile = true
                } label: {
                    Row(tile: .icon("plus"), title: "Bring in an Android backup", note: "The file Tempo for Android exports")
                }
                .buttonStyle(.press)
                Button {
                    asksDelete = true
                } label: {
                    HStack(spacing: 14) {
                        RowTile(content: .icon("trash"))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Delete everything")
                                .type(.bodyStrong)
                                .foregroundStyle(palette.danger)
                            Text("Workouts, plans, meals, weights and pictures")
                                .type(.small)
                                .foregroundStyle(palette.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 60)
                    .contentShape(.rect)
                }
                .buttonStyle(.press)
                .accessibilityIdentifier("delete-everything")
            }
            .padding(.top, 28)
            Text("Tempo never sells or shares your training.")
                .type(.small)
                .foregroundStyle(palette.muted)
                .padding(.top, 32)
        }
        .confirmationDialog("Delete everything?", isPresented: $asksDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) {
                Task {
                    await app.deleteEverything()
                }
            }
        } message: {
            Text(deleteNote)
        }
        .fileImporter(isPresented: $picksFile, allowedContentTypes: [.json, .plainText, .data]) { result in
            if case .success(let url) = result {
                bringIn(url)
            }
        }
    }

    private var hasAccount: Bool { profiles.current.account != nil }

    private var deleteNote: String {
        let export = "This removes it all from this phone and can't be undone. Export first if you want a copy."
        let pictures = app.pictures.all.isEmpty ? "" : " An export does not include your pictures."
        let account = hasAccount ? " It also signs you out. The workouts in your account stay there: delete the account to remove those too." : ""
        return export + pictures + account
    }

    private var exportNote: String {
        guard let first = app.app.sessions.first?.localDay else {
            return "One JSON file" + without
        }
        return "One JSON file, every set since \(Copy.month(first)) \(first.ymd.year)" + without
    }

    /// Said only to someone who has pictures: they are private, so they are never put in a file to share.
    private var without: String {
        app.pictures.all.isEmpty ? "" : ". Progress pictures are not in it."
    }

    private func bringIn(_ url: URL) {
        let app = app
        // Read at once: leave to open a picked file is not promised to last while other saves finish.
        let open = url.startAccessingSecurityScopedResource()
        let backup = Task.detached {
            defer {
                if open {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            return try Self.read(url)
        }
        app.change { store in
            do {
                let count = try await store.importAndroid(try await backup.value, now: Date(), zone: .current)
                await app.show(Toast(title: count == 0 ? "Nothing new in that file" : "\(Copy.count(count, "session")) added"))
            } catch {
                await app.show(Toast(icon: "x", title: "That file did not open", note: "Pick the backup Tempo for Android exports."))
            }
        }
    }

    /// Any file can be picked, so one far too big to be a backup is refused before it fills the memory.
    private nonisolated static func read(_ url: URL) throws -> Data {
        let most = 50_000_000
        let file = try FileHandle(forReadingFrom: url)
        defer {
            try? file.close()
        }
        let data = try file.read(upToCount: most + 1) ?? Data()
        guard data.count <= most else {
            throw CocoaError(.fileReadTooLarge)
        }
        return data
    }
}

/// The whole log as one file, written only when the person picks where it goes.
struct ExportFile: Transferable {
    let store: Store

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { export in
            let data = try await export.store.exportJSON(now: Date())
            let url = URL.temporaryDirectory.appending(path: "tempo-\(LocalDay(Date(), in: .current)).json")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return SentTransferredFile(url)
        }
    }

    /// Takes away the copies made for the share sheet, which nothing needs once it has handed them on.
    static func clean() {
        let folder = URL.temporaryDirectory
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix("tempo-") && file.pathExtension == "json" {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
