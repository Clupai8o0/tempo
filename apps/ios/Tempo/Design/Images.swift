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

/// A move's picture as tintable masks: the person, and the equipment and working muscle when they are separate.
/// The older pictograms hold person and equipment in one mask.
struct MovePicture: Sendable {
    let figure: UIImage
    let kit: UIImage?
    let muscle: UIImage?
}

/// Decoded move pictures. Each mask takes about 74 KB, so the cache keeps recent ones and drops the rest.
@MainActor
final class ThumbStore {
    static let shared = ThumbStore()
    private final class Entry {
        let picture: MovePicture

        init(_ picture: MovePicture) {
            self.picture = picture
        }
    }

    private let cache = NSCache<NSString, Entry>()
    private let folder = Bundle.main.url(forResource: "thumbs", withExtension: nil)

    init() {
        cache.totalCostLimit = 32 * 1024 * 1024
    }

    func cached(_ slug: String) -> MovePicture? {
        cache.object(forKey: slug as NSString)?.picture
    }

    /// Reads and decodes off the main thread, then keeps the result.
    func load(_ slug: String) async -> MovePicture? {
        if let hit = cached(slug) {
            return hit
        }
        guard let folder else {
            return nil
        }
        let picture = await Task.detached(priority: .userInitiated) { () -> MovePicture? in
            if let figure = Self.mask(folder.appending(path: "\(slug).solid.png")) {
                return MovePicture(
                    figure: figure,
                    kit: Self.mask(folder.appending(path: "\(slug).kit.png")),
                    muscle: Self.mask(folder.appending(path: "\(slug).muscle.png"))
                )
            }
            return Self.mask(folder.appending(path: "\(slug).png")).map { figure in
                MovePicture(figure: figure, kit: nil, muscle: Self.mask(folder.appending(path: "\(slug).muscle.png")))
            }
        }.value
        if let picture {
            let bytes = [picture.figure, picture.kit, picture.muscle].compactMap { $0?.cgImage }.reduce(0) { $0 + $1.bytesPerRow * $1.height }
            cache.setObject(Entry(picture), forKey: slug as NSString, cost: bytes)
        }
        return picture
    }

    private nonisolated static func mask(_ url: URL) -> UIImage? {
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let decoded = CGImageSourceCreateImageAtIndex(source, 0, options) else {
            return nil
        }
        return UIImage(cgImage: decoded).withRenderingMode(.alwaysTemplate)
    }
}

/// A move's picture. Shows a dumbbell for moves without one, such as a person's own.
struct Thumb: View {
    let slug: String
    @Environment(\.palette) private var palette
    @State private var picture: MovePicture?
    @State private var missing = false

    var body: some View {
        ZStack {
            if let shown = picture ?? ThumbStore.shared.cached(slug) {
                if let kit = shown.kit {
                    layer(kit, palette.muted)
                }
                layer(shown.figure, palette.ink)
                if let muscle = shown.muscle {
                    layer(muscle, palette.muscle)
                }
            } else if missing {
                Icon("dumbbell", size: 22)
                    .foregroundStyle(palette.muted)
            }
        }
        .accessibilityHidden(true)
        .task(id: slug) {
            picture = await ThumbStore.shared.load(slug)
            missing = picture == nil
        }
    }

    private func layer(_ mask: UIImage, _ colour: Color) -> some View {
        Image(uiImage: mask)
            .resizable()
            .scaledToFit()
            .foregroundStyle(colour)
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
