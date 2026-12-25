import CoreGraphics
import Foundation

public enum PhotoPose: String, CaseIterable, Sendable, Codable {
    case front, side, back
}

public struct ProgressPhoto: Sendable, Hashable, Identifiable {
    public var id: String
    public var day: LocalDay
    public var pose: PhotoPose

    public init(id: String, day: LocalDay, pose: PhotoPose) {
        self.id = id
        self.day = day
        self.pose = pose
    }
}

/// Why a progress photo call was refused before touching disk.
public enum ProgressPhotoError: Error, Sendable, Hashable {
    case invalidId
    case invalidImage
}

/// The folder of progress pictures. File name: `<day>_<pose>_<id>.jpg`, for example `2026-12-25_front_0199....jpg`.
public struct ProgressPhotoStore: Sendable {
    public static let width = 1280
    public static let quality = 0.8

    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// Oldest first (day, then id). Files with any other name are left alone and not listed. A missing folder is an empty list.
    public func all() -> [ProgressPhoto] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey]
        ) else {
            return []
        }
        var photos: [ProgressPhoto] = []
        for url in urls {
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  let photo = Self.parse(url.lastPathComponent) else {
                continue
            }
            photos.append(photo)
        }
        return photos.sorted { a, b in
            if a.day != b.day {
                return a.day < b.day
            }
            if a.id != b.id {
                return a.id < b.id
            }
            return a.pose.rawValue < b.pose.rawValue
        }
    }

    /// Shrinks and writes. Throws when the data is not a picture or cannot be written.
    @discardableResult
    public func keep(_ data: Data, as photo: ProgressPhoto) throws -> ProgressPhoto {
        let target = try file(for: photo)
        guard let jpeg = PhotoFile.shrink(data, width: Self.width, quality: Self.quality) else {
            throw ProgressPhotoError.invalidImage
        }
        try write(jpeg, to: target)
        return photo
    }

    /// Moves a picture to another day or pose, keeping its id. Same place: nothing happens.
    @discardableResult
    public func change(_ photo: ProgressPhoto, day: LocalDay, pose: PhotoPose) throws -> ProgressPhoto {
        let from = try file(for: photo)
        if photo.day == day && photo.pose == pose {
            return photo
        }
        let moved = ProgressPhoto(id: photo.id, day: day, pose: pose)
        let to = try file(for: moved)
        try FileManager.default.moveItem(at: from, to: to)
        return moved
    }

    public func image(_ photo: ProgressPhoto, longest: Double) -> CGImage? {
        guard let url = try? file(for: photo) else {
            return nil
        }
        return PhotoFile.image(at: url, longest: longest)
    }

    /// The stored file as it is, for undo.
    public func data(_ photo: ProgressPhoto) -> Data? {
        guard let url = try? file(for: photo) else {
            return nil
        }
        return try? Data(contentsOf: url)
    }

    /// Puts back a file read with `data`, byte for byte, without shrinking it again.
    public func restore(_ data: Data, as photo: ProgressPhoto) throws {
        let target = try file(for: photo)
        try write(data, to: target)
    }

    /// Removing one that is already gone is fine.
    public func delete(_ photo: ProgressPhoto) throws {
        let target = try file(for: photo)
        do {
            try FileManager.default.removeItem(at: target)
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }

    /// Removes the folder and everything in it. Fine when there is none.
    public func deleteAll() throws {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }

    private func file(for photo: ProgressPhoto) throws -> URL {
        guard Self.isValidId(photo.id) else {
            throw ProgressPhotoError.invalidId
        }
        return folder.appending(path: "\(photo.day)_\(photo.pose.rawValue)_\(photo.id).jpg", directoryHint: .notDirectory)
    }

    /// Kept in iCloud or Finder backups so a new phone keeps years of pictures, and locked whenever the phone is locked.
    private func write(_ bytes: Data, to target: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try bytes.write(to: target, options: [.atomic, .completeFileProtection])
    }

    private static func parse(_ name: String) -> ProgressPhoto? {
        guard name.hasSuffix(".jpg") else {
            return nil
        }
        let stem = name.dropLast(4)
        let parts = stem.split(separator: "_", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let day = LocalDay(String(parts[0])),
              let pose = PhotoPose(rawValue: String(parts[1])) else {
            return nil
        }
        let id = String(parts[2])
        guard isValidId(id) else {
            return nil
        }
        return ProgressPhoto(id: id, day: day, pose: pose)
    }

    private static func isValidId(_ id: String) -> Bool {
        !id.isEmpty && id.utf8.allSatisfy { byte in
            (0x30...0x39).contains(byte)
                || (0x41...0x5A).contains(byte)
                || (0x61...0x7A).contains(byte)
                || byte == 0x2D
        }
    }
}
