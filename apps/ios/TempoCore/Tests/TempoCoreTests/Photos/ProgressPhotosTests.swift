import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import TempoCore

@Suite("Progress photo store")
struct ProgressPhotosTests {
    private static func tempFolder() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "progress-photos-\(UUID().uuidString)")
    }

    @Test("A missing folder lists as empty and accepts deletes quietly")
    func missingFolder() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)
        let sample = ProgressPhoto(id: "0199-a", day: LocalDay(year: 2026, month: 12, day: 25), pose: .front)

        #expect(store.all().isEmpty)
        #expect(store.data(sample) == nil)
        #expect(store.image(sample, longest: 200) == nil)
        try store.delete(sample)
        try store.deleteAll()
        #expect(!FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)))
    }

    @Test("Keep shrinks to 1280 wide, strips camera data, stays in backups, and rejects garbage")
    func keepAndRead() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)

        let raw = try PhotoFileTests.makeJPEG(width: 2400, height: 1800, properties: [
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 37.8136,
                kCGImagePropertyGPSLatitudeRef: "S",
            ],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 09:00:00",
                kCGImagePropertyExifOffsetTimeOriginal: "+11:00",
            ],
            kCGImagePropertyTIFFDictionary: [
                kCGImagePropertyTIFFMake: "Apple",
                kCGImagePropertyTIFFModel: "iPhone",
            ],
        ])
        let photo = ProgressPhoto(id: "0199a8f0-0001", day: LocalDay(year: 2026, month: 12, day: 25), pose: .front)
        let kept = try store.keep(raw, as: photo)
        #expect(kept == photo)
        #expect(store.all() == [photo])

        let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup != true)

        let stored = try #require(store.data(photo))
        let source = try #require(CGImageSourceCreateWithData(stored as CFData, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(props[kCGImagePropertyPixelWidth] as? Int == ProgressPhotoStore.width)
        #expect(props[kCGImagePropertyPixelHeight] as? Int == 960)
        #expect(props[kCGImagePropertyGPSDictionary] == nil)
        #expect(props[kCGImagePropertyTIFFDictionary] == nil)
        #expect(PhotoFile.takenAt(stored, zone: .gmt) == nil)

        let thumb = try #require(store.image(photo, longest: 320))
        #expect(thumb.width == 320)
        #expect(thumb.height == 240)

        let bad = ProgressPhoto(id: "0199a8f0-0002", day: LocalDay(year: 2026, month: 12, day: 25), pose: .side)
        #expect(throws: (any Error).self) {
            try store.keep(Data("not a picture".utf8), as: bad)
        }
        #expect(store.all() == [photo])
    }

    /// Sorting is by day, then id, even when pose names would sort the other way alphabetically.
    @Test("Listing returns oldest first by day, then id")
    func ordering() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)
        let raw = try PhotoFileTests.makeJPEG(width: 200, height: 200)

        let d1 = LocalDay(year: 2026, month: 12, day: 20)
        let d2 = LocalDay(year: 2026, month: 12, day: 25)
        let d3 = LocalDay(year: 2027, month: 1, day: 2)

        let first = ProgressPhoto(id: "0199-z", day: d1, pose: .side)
        let second = ProgressPhoto(id: "0199-a", day: d2, pose: .side)
        let third = ProgressPhoto(id: "0199-b", day: d2, pose: .back)
        let fourth = ProgressPhoto(id: "0199-c", day: d2, pose: .front)
        let fifth = ProgressPhoto(id: "0199-0", day: d3, pose: .front)

        for item in [fourth, fifth, second, first, third] {
            try store.keep(raw, as: item)
        }
        #expect(store.all() == [first, second, third, fourth, fifth])
    }

    @Test("Strict name parsing ignores other files and leaves them untouched")
    func strictNamesAndStrangers() throws {
        let folder = Self.tempFolder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)

        let valid = ProgressPhoto(id: "Abc-123", day: LocalDay(year: 2026, month: 12, day: 25), pose: .back)
        try store.keep(PhotoFileTests.makeJPEG(width: 120, height: 120), as: valid)

        let ignoredFiles = [
            "notes.txt",
            ".DS_Store",
            "2026-02-29_front_leap.jpg",
            "2026-12-5_front_short.jpg",
            "2026-12-25_left_pose.jpg",
            "2026-12-25_front_.jpg",
            "2026-12-25_front_extra_part.jpg",
            "2026-12-25_front_bad.dot.jpg",
            "2026-12-25_front_abc.jpeg",
            "2026-12-25_front_abc.JPG",
        ]
        for name in ignoredFiles {
            try Data(name.utf8).write(to: folder.appending(path: name))
        }
        let subFolder = folder.appending(path: "2026-12-25_front_dir.jpg")
        try FileManager.default.createDirectory(at: subFolder, withIntermediateDirectories: true)

        #expect(store.all() == [valid])
        for name in ignoredFiles {
            #expect(try Data(contentsOf: folder.appending(path: name)) == Data(name.utf8))
        }
        #expect(FileManager.default.fileExists(atPath: subFolder.path(percentEncoded: false)))
    }

    @Test("Change moves a picture to another day or pose without re-encoding, and same place is a no-op")
    func changeDayAndPose() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)

        let start = ProgressPhoto(id: "0199-move", day: LocalDay(year: 2026, month: 12, day: 24), pose: .front)
        try store.keep(PhotoFileTests.makeJPEG(width: 300, height: 400), as: start)
        let originalBytes = try #require(store.data(start))

        let same = try store.change(start, day: start.day, pose: start.pose)
        #expect(same == start)
        #expect(store.data(start) == originalBytes)

        let nextDay = LocalDay(year: 2026, month: 12, day: 25)
        let moved = try store.change(start, day: nextDay, pose: .side)
        #expect(moved == ProgressPhoto(id: "0199-move", day: nextDay, pose: .side))
        #expect(store.data(start) == nil)
        #expect(store.data(moved) == originalBytes)
        #expect(store.all() == [moved])

        let missing = ProgressPhoto(id: "0199-gone", day: start.day, pose: .back)
        #expect(throws: (any Error).self) {
            try store.change(missing, day: nextDay, pose: .front)
        }
    }

    @Test("Delete is idempotent and restore writes the exact bytes back")
    func deleteAndRestore() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)

        let photo = ProgressPhoto(id: "0199-undo", day: LocalDay(year: 2026, month: 12, day: 25), pose: .side)
        try store.keep(PhotoFileTests.makeJPEG(width: 500, height: 700), as: photo)
        let saved = try #require(store.data(photo))

        try store.delete(photo)
        #expect(store.all().isEmpty)
        #expect(store.data(photo) == nil)

        // Deleting a second time is fine.
        try store.delete(photo)

        // Even after the whole folder is gone, restore recreates it byte for byte.
        try store.deleteAll()
        try store.restore(saved, as: photo)
        #expect(store.all() == [photo])
        #expect(store.data(photo) == saved)
    }

    @Test("Delete all removes the folder and everything in it, and is fine when already gone")
    func deleteAll() throws {
        let folder = Self.tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ProgressPhotoStore(folder: folder)

        let photo = ProgressPhoto(id: "0199-clear", day: LocalDay(year: 2026, month: 12, day: 25), pose: .front)
        try store.keep(PhotoFileTests.makeJPEG(width: 100, height: 100), as: photo)
        try Data("extra".utf8).write(to: folder.appending(path: "extra.txt"))

        try store.deleteAll()
        #expect(!FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)))
        #expect(store.all().isEmpty)

        try store.deleteAll()
    }

    @Test("Bad ids are refused everywhere", arguments: [
        "", "with_underscore", "../escape", "slash/id", "dot.id", "with space", "café", "bad$id",
    ])
    func badIds(_ badId: String) throws {
        let root = Self.tempFolder()
        let folder = root.appending(path: "inside")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let canary = root.appending(path: "2026-12-25_front_escape.jpg")
        try Data("keep".utf8).write(to: canary)

        let store = ProgressPhotoStore(folder: folder)
        let day = LocalDay(year: 2026, month: 12, day: 25)
        let bad = ProgressPhoto(id: badId, day: day, pose: .front)
        let jpeg = try PhotoFileTests.makeJPEG(width: 80, height: 80)

        #expect(throws: (any Error).self) {
            try store.keep(jpeg, as: bad)
        }
        #expect(throws: (any Error).self) {
            try store.change(bad, day: day, pose: .front)
        }
        #expect(throws: (any Error).self) {
            try store.change(bad, day: day + 1, pose: .side)
        }
        #expect(throws: (any Error).self) {
            try store.restore(jpeg, as: bad)
        }
        #expect(throws: (any Error).self) {
            try store.delete(bad)
        }
        #expect(store.data(bad) == nil)
        #expect(store.image(bad, longest: 100) == nil)
        #expect(FileManager.default.fileExists(atPath: canary.path(percentEncoded: false)))
    }
}
