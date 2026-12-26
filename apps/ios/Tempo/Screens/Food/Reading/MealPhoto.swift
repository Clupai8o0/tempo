#if FOOD_AI
import SwiftUI

/// A logged meal's photo, or the meal icon while it loads and when it is gone.
struct MealPhoto: View {
    let id: String
    /// The longer side it is decoded at, in pixels.
    let longest: Double
    @State private var image: UIImage?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Icon("meal", size: 22)
                }
            }
            .background(palette.surface2)
            .clipShape(.rect(cornerRadius: 14))
            .accessibilityHidden(true)
            .task(id: id) {
                image = await app.mealPhotos.image(id, longest: longest)
            }
    }
}
#endif
