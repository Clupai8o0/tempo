#if FOOD_AI
import Foundation
import ImageIO
import TempoCore
import UIKit
import UniformTypeIdentifiers

/// Photos of meals. They stay on this phone, filed under the meal's id; only a small copy is sent to be read.
enum MealPhotos {
    /// Wide enough for a plate or a scale to be read, small enough to send quickly.
    static let width = 768

    private static var folder: URL {
        #if DEBUG
        if Demo.name != nil {
            return .temporaryDirectory.appending(path: "DemoMealPhotos")
        }
        #endif
        return .applicationSupportDirectory.appending(path: "MealPhotos")
    }

    private static func file(_ id: String) -> URL {
        folder.appending(path: "\(id).jpg")
    }

    /// The upright photo as a JPEG at most `width` wide, without its place, time or camera details.
    static func shrink(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let across = about[kCGImagePropertyPixelWidth] as? Double, let down = about[kCGImagePropertyPixelHeight] as? Double,
              across > 0, down > 0 else {
            return nil
        }
        // Orientations 5 to 8 are quarter turns, so the stored sides are swapped.
        let turned = (about[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        let scale = min(1, Double(width) / (turned ? down : across))
        guard let image = thumbnail(source, longest: max(across, down) * scale) else {
            return nil
        }
        let out = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(writer, image, [kCGImageDestinationLossyCompressionQuality: 0.6] as CFDictionary)
        return CGImageDestinationFinalize(writer) ? out as Data : nil
    }

    private static func thumbnail(_ source: CGImageSource, longest: Double) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, longest.rounded()),
        ] as CFDictionary)
    }

    /// A lost photo is only a missing picture, so failing to keep one never stops a meal.
    static func keep(_ jpeg: Data, for id: String) {
        var folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // They never leave the phone, so not in its backups either.
        var here = URLResourceValues()
        here.isExcludedFromBackup = true
        try? folder.setResourceValues(here)
        try? jpeg.write(to: file(id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// The meal's photo, decoded at about the size it is shown.
    static func image(_ id: String, longest: Double) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            CGImageSourceCreateWithURL(file(id) as CFURL, nil).flatMap { thumbnail($0, longest: longest) }.map { UIImage(cgImage: $0) }
        }.value
    }

    /// Removes photos whose meal is gone. They outlive a delete until the next launch, so Undo brings the photo back too.
    static func tidy(_ store: Store) async {
        // Listed before asking the database: a photo saved meanwhile is not on the list.
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        guard !files.isEmpty, let live = try? await store.photoMealIds() else {
            return
        }
        for file in files where !live.contains(file.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
#endif
