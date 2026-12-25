#if FOOD_AI
import Foundation
import TempoCore
import UIKit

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
        PhotoFile.shrink(data, width: width, quality: 0.6)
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
            PhotoFile.image(at: file(id), longest: longest).map { UIImage(cgImage: $0) }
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
