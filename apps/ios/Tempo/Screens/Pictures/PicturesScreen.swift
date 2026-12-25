import SwiftUI
import TempoCore

/// Then and now first, then every picture of that side.
struct PicturesScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var picked: PhotoPose?
    /// Every day's weight, further back than the snapshot goes.
    @State private var weights: [LocalDay: Double] = [:]

    var body: some View {
        let all = app.pictures.all
        let poses = PhotoPose.allCases.filter { pose in all.contains { $0.pose == pose } }
        let pose = picked.flatMap { poses.contains($0) ? $0 : nil } ?? poses.first
        let shown = all.filter { $0.pose == pose }
        Page {
            BackBar {
                app.back()
            }
            ScreenTitle("Progress pictures", note: "They stay on this phone and in its backup. Nothing is uploaded.")
            if poses.count > 1 {
                ChipFlow(options: poses.map { ($0, $0.title) }) { value in
                    pose == value
                } pick: { value in
                    picked = value
                }
                .padding(.top, 24)
            }
            if let now = shown.last {
                let then = shown.dropLast().first { $0.id == app.pictures.from[now.pose] } ?? shown[0]
                Group {
                    if then.id == now.id {
                        first(now)
                    } else {
                        PictureCompare(then: then, now: now, weights: weights)
                    }
                }
                .padding(.top, 20)
            } else {
                Text("Same spot, same light, every few weeks. You will see here what a scale cannot show.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 24)
            }
            TButton("Add a picture", icon: "camera", fill: true) {
                app.sheet = .addPicture
            }
            .accessibilityIdentifier("add-picture")
            .padding(.top, 24)
            if shown.count > 1 {
                SectionHead("Every picture", trailing: Copy.count(shown.count, "picture"))
                grid(shown)
            }
        }
        .task(id: app.version) {
            weights = (try? await app.store?.dayWeights()) ?? weights
        }
    }

    private func first(_ photo: ProgressPhoto) -> some View {
        Button {
            app.sheet = .picture(photo)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Picture(photo: photo, longest: 1200, radius: Metrics.radiusLarge)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .frame(maxWidth: 260)
                Text("\(PictureWords.date(photo.day, today: app.today)). The next one goes beside it.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(photo.pose.title), \(Copy.date(photo.day))")
    }

    private func grid(_ shown: [ProgressPhoto]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: typeSize < .accessibility1 ? 3 : 2), spacing: 18) {
            ForEach(shown.reversed()) { photo in
                Button {
                    app.sheet = .picture(photo)
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        Picture(photo: photo, longest: 480)
                            .aspectRatio(3 / 4, contentMode: .fit)
                        Text(PictureWords.date(photo.day, today: app.today))
                            .type(.caption)
                            .foregroundStyle(palette.muted)
                    }
                }
                .buttonStyle(.press)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("\(photo.pose.title), \(Copy.date(photo.day))")
            }
        }
    }
}
