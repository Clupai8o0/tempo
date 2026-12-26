#if FOOD_AI
import Foundation
import TempoCore
import UIKit

/// One person's photos of meals. They stay on this phone, filed under the meal's id; only a small copy is sent to be read.
struct MealPhotos: Sendable {
    /// Wide enough for a plate or a scale to be read, small enough to send quickly.
    static let width = 768
    static let quality = 0.6

    let folder: URL

    private func file(_ id: String) -> URL {
        folder.appending(path: "\(id).jpg")
    }

    /// A lost photo is only a missing picture, so failing to keep one never stops a meal.
    func keep(_ jpeg: Data, for id: String) {
        var folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // They never leave the phone, so not in its backups either.
        var here = URLResourceValues()
        here.isExcludedFromBackup = true
        try? folder.setResourceValues(here)
        try? jpeg.write(to: file(id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// The meal's photo, decoded at about the size it is shown.
    func image(_ id: String, longest: Double) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            PhotoFile.image(at: file(id), longest: longest).map { UIImage(cgImage: $0) }
        }.value
    }

    /// Removes photos whose meal is gone. They outlive a delete until the next launch, so Undo brings the photo back too.
    func tidy(_ store: Store) async {
        // Listed before asking the database: a photo saved meanwhile is not on the list.
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        guard !files.isEmpty, let live = try? await store.photoMealIds() else {
            return
        }
        for file in files where !live.contains(file.deletingPathExtension().lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
#endif
