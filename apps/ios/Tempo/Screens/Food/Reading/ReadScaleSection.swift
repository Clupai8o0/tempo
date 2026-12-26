#if FOOD_AI
import SwiftUI
import TempoCore

/// A photo of the scale, for the weigh-in sheet. Only suggests a number; saving stays the person's tap.
struct ReadScaleSection: View {
    let onRead: (Double, String?) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @AppStorage(ReadConsent.key) private var allowed = false
    @State private var open = false
    @State private var photo: Data?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !open {
                TButton("Read my scale", icon: "camera", kind: .ghost, fill: true) {
                    open = true
                }
                .accessibilityIdentifier("read-scale")
            } else if !allowed {
                ReadConsentPanel { yes in
                    allowed = yes
                    open = yes
                }
                .padding(.top, 14)
            } else if photo != nil {
                HStack(spacing: 14) {
                    ProgressView()
                        .tint(palette.accent)
                    Text("Reading the scale. This takes a few seconds.")
                        .type(.body)
                        .foregroundStyle(palette.text2)
                }
                .padding(.vertical, 14)
            } else {
                Text(problem ?? "Fit the whole display in the photo.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 14)
                PhotoChoice(width: MealPhotos.width, quality: MealPhotos.quality) { photo = $0.jpeg }
            }
        }
        .task(id: photo) {
            if let photo {
                await read(photo)
            }
        }
    }

    private func read(_ jpeg: Data) async {
        do {
            let reading = try await app.reader.weight(jpeg: jpeg)
            guard !Task.isCancelled else {
                return
            }
            if let kg = reading.kg {
                problem = nil
                open = false
                onRead(kg, reading.shownAs)
            } else {
                problem = "The number was not clear. Try again closer up, or type it."
            }
        } catch {
            guard !Task.isCancelled else {
                return
            }
            problem = ((error as? ReadProblem) ?? .unavailable).words
        }
        photo = nil
    }
}
#endif
