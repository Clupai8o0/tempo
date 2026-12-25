import SwiftUI
import TempoCore

/// One progress picture, covered whenever the app is not in front so it never shows in the app switcher.
struct Picture: View {
    let photo: ProgressPhoto
    /// The longer side it is decoded at, in pixels.
    let longest: Double
    var radius = Metrics.radius
    /// All of it with bars at the sides, rather than filled to the edges with the ends cut off.
    var whole = false
    @State private var image: UIImage?
    @State private var missing = false
    @State private var loaded: ProgressPhoto?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Color.clear
            .overlay {
                if scenePhase == .active, let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: whole ? .fit : .fill)
                } else if missing || scenePhase != .active {
                    Icon("camera", size: 22)
                        .foregroundStyle(palette.muted)
                }
            }
            .background(palette.surface2)
            .clipShape(.rect(cornerRadius: radius))
            .contentShape(.rect)
            // Again on the way back: a picture asked for while the phone was locked could not be read.
            .task(id: Load(photo: photo, active: scenePhase == .active)) {
                guard loaded != photo else {
                    return
                }
                let folder = app.pictures.folder
                let (photo, longest) = (photo, longest)
                let read = await Task.detached(priority: .userInitiated) {
                    folder.image(photo, longest: longest).map { UIImage(cgImage: $0) }
                }.value
                guard !Task.isCancelled else {
                    return
                }
                image = read
                missing = image == nil
                loaded = missing ? nil : photo
            }
    }

    private struct Load: Hashable {
        let photo: ProgressPhoto
        let active: Bool
    }
}

/// The oldest or picked picture beside the newest of the same side.
struct PictureCompare: View {
    let then: ProgressPhoto
    let now: ProgressPhoto
    let weights: [LocalDay: Double]
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                side("Then", then)
                side("Now", now)
            }
            Text("\(PictureWords.apart(then.day, now.day)).")
                .type(.small)
                .foregroundStyle(palette.muted)
        }
    }

    private func side(_ title: String, _ photo: ProgressPhoto) -> some View {
        Button {
            app.sheet = .picture(photo)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Picture(photo: photo, longest: 1000, radius: Metrics.radiusLarge)
                    .aspectRatio(3 / 4, contentMode: .fit)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .type(.bodyStrong)
                    Text(caption(photo))
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(title), \(photo.pose.title.lowercased()), \(caption(photo))")
    }

    private func caption(_ photo: ProgressPhoto) -> String {
        let day = PictureWords.date(photo.day, today: app.today)
        return weights[photo.day].map { "\(day), \(BodyWords.full($0, app.unit))" } ?? day
    }
}
