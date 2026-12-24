import ImageIO
import SwiftUI
import UIKit

/// A stroke icon from the asset catalogue, sized with the text around it.
struct Icon: View {
    let name: String
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    private let size: CGFloat

    init(_ name: String, size: CGFloat = 24) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image("Icons/\(name)")
            .resizable()
            .renderingMode(.template)
            .frame(width: size * min(scale, 1.4), height: size * min(scale, 1.4))
            .accessibilityHidden(true)
    }
}

/// Line art of people training: black ink on nothing, tinted to the theme.
struct Art: View {
    let name: String
    var onAccent = false
    @Environment(\.palette) private var palette

    var body: some View {
        Image("Art/\(name)")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(onAccent ? palette.onAccent : palette.ink)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

/// Decoded move pictures. They are tiny alpha masks, so the whole catalogue fits in a few megabytes.
@MainActor
final class ThumbStore {
    static let shared = ThumbStore()
    private let cache = NSCache<NSString, UIImage>()
    private let folder = Bundle.main.url(forResource: "thumbs", withExtension: nil)

    init() {
        cache.countLimit = 400
    }

    func cached(_ slug: String) -> UIImage? {
        cache.object(forKey: slug as NSString)
    }

    /// Reads and decodes off the main thread, then keeps the result.
    func load(_ slug: String) async -> UIImage? {
        if let hit = cached(slug) {
            return hit
        }
        guard let url = folder?.appending(path: "\(slug).png") else {
            return nil
        }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let decoded = CGImageSourceCreateImageAtIndex(source, 0, options) else {
                return nil
            }
            return UIImage(cgImage: decoded).withRenderingMode(.alwaysTemplate)
        }.value
        if let image {
            cache.setObject(image, forKey: slug as NSString)
        }
        return image
    }
}

/// A move's pictogram. Shows a dumbbell for moves without one, such as a person's own.
struct Thumb: View {
    let slug: String
    @Environment(\.palette) private var palette
    @State private var image: UIImage?
    @State private var missing = false

    var body: some View {
        ZStack {
            if let shown = image ?? ThumbStore.shared.cached(slug) {
                Image(uiImage: shown)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(palette.ink)
            } else if missing {
                Icon("dumbbell", size: 22)
                    .foregroundStyle(palette.muted)
            }
        }
        .accessibilityHidden(true)
        .task(id: slug) {
            image = await ThumbStore.shared.load(slug)
            missing = image == nil
        }
    }
}

/// A person's picture: one of the drawn faces, or their first letter.
struct Avatar: View {
    let avatar: String
    let name: String
    var size: CGFloat = 44
    @Environment(\.palette) private var palette

    static let choices = ["avatar_woman", "avatar_man", "avatar_nb", "avatar_older", "initials"]

    var body: some View {
        ZStack {
            Circle().fill(palette.surface2)
            if avatar == "initials" || avatar.isEmpty {
                Text(name.trimmingCharacters(in: .whitespaces).prefix(1).uppercased())
                    .font(.custom(FontName.displayBold, fixedSize: size * 0.43))
                    .foregroundStyle(palette.accent)
            } else {
                Art(name: avatar)
                    .scaleEffect(1.12)
                    .offset(y: size * 0.056)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
