import SwiftUI
import TempoCore

/// Take or pick a picture, then say which side it is and which day it belongs to.
struct AddPictureSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var photo: ChosenPhoto?
    @State private var preview: UIImage?
    @State private var pose = PhotoPose.front
    @State private var day = LocalDay(number: 0)
    @State private var saving = false
    @State private var failed = false

    var body: some View {
        SheetBody("Add a picture", note: photo == nil ? "Same spot, same light and the same distance make it easy to compare." : nil) {
            if photo == nil {
                PhotoChoice(width: ProgressPhotoStore.width, quality: ProgressPhotoStore.quality) { chosen in
                    start(chosen)
                }
                .padding(.top, 22)
            } else {
                if let preview {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFit()
                        .overlay(scenePhase == .active ? .clear : palette.surface2)
                        .clipShape(.rect(cornerRadius: Metrics.radius))
                        .frame(maxHeight: 300)
                        .accessibilityLabel("The picture you chose")
                        .padding(.top, 20)
                }
                PictureDetails(pose: $pose, day: $day)
                if failed {
                    Text("The picture did not save. The phone may be almost full.")
                        .type(.small)
                        .foregroundStyle(palette.danger)
                        .padding(.top, 14)
                }
                TButton("Save", fill: true) {
                    save(another: false)
                }
                .disabled(saving)
                .accessibilityIdentifier("save-picture")
                .padding(.top, 28)
                TButton("Save and add another", kind: .ghost, fill: true) {
                    save(another: true)
                }
                .disabled(saving)
                .accessibilityIdentifier("save-picture-more")
                .padding(.top, 8)
            }
        }
    }

    private func start(_ chosen: ChosenPhoto) {
        day = app.pictureDay(chosen.takenAt)
        // The first side this day does not have yet.
        let had = Set(app.pictures.on(day).map(\.pose))
        pose = PhotoPose.allCases.first { !had.contains($0) } ?? .front
        preview = UIImage(data: chosen.jpeg)
        failed = false
        photo = chosen
    }

    private func save(another: Bool) {
        guard let photo, !saving else {
            return
        }
        saving = true
        let turn = app.sheetTurn
        Task {
            let saved = await app.addPicture(photo.jpeg, day: day, pose: pose)
            saving = false
            failed = !saved
            guard saved else {
                return
            }
            if another {
                self.photo = nil
                preview = nil
            } else {
                app.closeSheet(ifStill: turn)
            }
        }
    }
}

/// Which side a picture shows and the day it was taken.
private struct PictureDetails: View {
    @Binding var pose: PhotoPose
    @Binding var day: LocalDay
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        FieldLabel("Which side?")
        ChipFlow(options: PhotoPose.allCases.map { ($0, $0.title) }) { value in
            pose == value
        } pick: { value in
            pose = value
        }
        DatePicker(selection: date, in: ...noon(app.app.food.day), displayedComponents: .date) {
            Text("Taken on")
                .type(.bodyStrong)
        }
        .tint(palette.accent)
        .frame(minHeight: Metrics.tap)
        .padding(.top, 24)
    }

    private var date: Binding<Date> {
        Binding {
            noon(day)
        } set: { date in
            day = LocalDay(date, in: .current)
        }
    }

    /// Midday is on the same calendar day in every zone's summer and winter time.
    private func noon(_ day: LocalDay) -> Date {
        let midnight = Double(day.number) * 86_400
        let guess = Date(timeIntervalSince1970: midnight + 43_200)
        return guess.addingTimeInterval(-Double(TimeZone.current.secondsFromGMT(for: guess)))
    }
}

/// One picture, large, with its day and side to correct.
struct PictureSheet: View {
    let photo: ProgressPhoto
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var pose: PhotoPose
    @State private var day: LocalDay
    @State private var weight: Double?

    init(photo: ProgressPhoto) {
        self.photo = photo
        _pose = State(initialValue: photo.pose)
        _day = State(initialValue: photo.day)
    }

    var body: some View {
        let same = app.pictures.all.filter { $0.pose == photo.pose }
        SheetBody(Copy.listed(photo.day, today: app.today), note: weight.map { "\(BodyWords.full($0, app.unit)) that day." }) {
            Picture(photo: photo, longest: 1700, radius: Metrics.radiusLarge, whole: true)
                .aspectRatio(3 / 4, contentMode: .fit)
                .accessibilityElement()
                .accessibilityLabel("\(photo.pose.title) picture")
                .accessibilityAddTraits(.isImage)
                .padding(.top, 20)
            if same.count > 2, same.last?.id != photo.id {
                TButton("Compare with the newest", kind: .soft, fill: true) {
                    app.pictures.from[photo.pose] = photo.id
                    app.pictures.side = photo.pose
                    app.sheet = nil
                    if app.paths[app.tab]?.last != .pictures {
                        app.open(.pictures)
                    }
                }
                .environment(\.palette, palette.raised)
                .accessibilityIdentifier("compare-picture")
                .padding(.top, 20)
            }
            PictureDetails(pose: $pose, day: $day)
            if pose != photo.pose || day != photo.day {
                TButton("Save changes", fill: true) {
                    app.sheet = nil
                    app.movePicture(photo, day: day, pose: pose)
                }
                .accessibilityIdentifier("save-changes")
                .padding(.top, 24)
            }
            TButton("Delete", icon: "trash", kind: .ghost, fill: true) {
                app.sheet = nil
                app.deletePicture(photo)
            }
            .accessibilityIdentifier("delete-picture")
            .padding(.top, 16)
        }
        .task {
            weight = try? await app.store?.dayWeights()[photo.day]
        }
    }
}
