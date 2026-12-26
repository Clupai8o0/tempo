import Foundation
import Testing
@testable import TempoCore

@Suite("People on this phone")
struct ProfileListTests {
    private let support = URL.temporaryDirectory.appending(path: "profiles-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let day = Date(timeIntervalSince1970: 1_000_000)

    private func made(_ id: String, _ days: Double, account: Account? = nil) -> DeviceProfile {
        DeviceProfile(id: id, name: id, theme: "ember", lastUsed: day.addingTimeInterval(days * 86_400), account: account)
    }

    @Test("The first person's files stay where they always were")
    func places() {
        let first = ProfilePlace(id: ProfileList.firstId, in: support)
        #expect(first.database == support.appending(path: "Database", directoryHint: .isDirectory))
        #expect(first.pictures == support.appending(path: "ProgressPictures", directoryHint: .isDirectory))
        #expect(first.mealPhotos == support.appending(path: "MealPhotos", directoryHint: .isDirectory))
        #expect(ProfilePlace(id: "b", in: support).database.path.hasSuffix("/Profiles/b/Database"))
    }

    @Test("Adding, switching and removing, with always someone left")
    func people() {
        var list = ProfileList(first: made("first", 0))
        list.remove("first")
        #expect(list.current.id == "first")
        list.add(made("b", 1, account: Account(id: "acc", email: "b@example.com")))
        list.add(made("b", 5))
        list.add(made("c", 2))
        #expect(list.profiles.count == 3)
        #expect(list.current.id == "first")
        #expect(list.holding(account: "acc")?.id == "b")
        #expect(list.holding(account: "other") == nil)
        list.use("b", now: day.addingTimeInterval(9 * 86_400))
        #expect(list.recent.map(\.id) == ["b", "c", "first"])
        list.use("nobody", now: day)
        #expect(list.current.id == "b")
        list.remove("b")
        #expect(list.current.id == "c")
        list.update("c") { $0.name = "Cy" }
        #expect(list.current.name == "Cy")
    }

    @Test("The list comes back as it was saved")
    func saved() throws {
        defer { try? FileManager.default.removeItem(at: support) }
        var list = ProfileList(first: made("first", 0))
        list.add(made("b", 1, account: Account(id: "acc", email: "b@example.com", name: "Bo")))
        list.use("b", now: day)
        #expect(!ProfileList.isSaved(in: support))
        try list.save(to: support)
        #expect(ProfileList.isSaved(in: support))
        #expect(ProfileList.load(from: support, theme: "ink", now: day) == list)
    }

    @Test("A phone from before has one person, and a broken list finds everyone again")
    func recovered() throws {
        defer { try? FileManager.default.removeItem(at: support) }
        let old = ProfileList.load(from: support, theme: "ink", now: day)
        #expect(old.profiles.map(\.id) == ["first"])
        #expect(old.current.theme == "ink")
        for id in ["b", "c"] {
            try FileManager.default.createDirectory(at: ProfilePlace(id: id, in: support).database, withIntermediateDirectories: true)
        }
        try FileManager.default.createDirectory(at: support.appending(path: "Profiles/empty"), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: support.appending(path: "profiles.json"))
        let list = ProfileList.load(from: support, theme: "ink", now: day)
        #expect(list.profiles.map(\.id) == ["first", "b", "c"])
        #expect(list.current.id == "first")
    }

    @Test("Someone whose name could not be saved on the list is still found, and someone taken off it is not")
    func reconciled() throws {
        defer { try? FileManager.default.removeItem(at: support) }
        var list = ProfileList(first: made("first", 0))
        list.add(made("b", 1))
        list.use("b", now: day)
        list.remove("first")
        try list.save(to: support)
        #expect(ProfileList.load(from: support, theme: "ink", now: day) == list)
        for id in ["b", "c"] {
            try FileManager.default.createDirectory(at: ProfilePlace(id: id, in: support).database, withIntermediateDirectories: true)
        }
        let found = ProfileList.load(from: support, theme: "ink", now: day)
        #expect(found.profiles.map(\.id) == ["b", "c"])
        #expect(found.current == list.current)
    }

    @Test("Deleting one person leaves the others' files alone")
    func deleted() throws {
        defer { try? FileManager.default.removeItem(at: support) }
        for id in ["first", "b"] {
            let place = ProfilePlace(id: id, in: support)
            for folder in [place.database, place.pictures] {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
        }
        try ProfilePlace(id: "first", in: support).delete()
        #expect(!FileManager.default.fileExists(atPath: support.appending(path: "Database").path))
        #expect(FileManager.default.fileExists(atPath: ProfilePlace(id: "b", in: support).database.path))
        try ProfilePlace(id: "b", in: support).delete()
        #expect(!FileManager.default.fileExists(atPath: ProfilePlace(id: "b", in: support).pictures.path))
    }

    @Test("Closing one person's log lets it be opened again, and nothing writes to the closed one")
    func closed() async throws {
        defer { try? FileManager.default.removeItem(at: support) }
        let place = ProfilePlace(id: "b", in: support)
        let store = try await Fixed.store(.openOnDisk(in: place.database))
        try store.close()
        await #expect(throws: (any Error).self) {
            _ = try await store.read { try Store.person($0) }
        }
        let again = Store(database: try .openOnDisk(in: place.database), catalogue: Catalogue(moves: []))
        #expect(try await again.read { try Store.person($0) }?.displayName == "Sam")
        try again.close()
        try place.delete()
        #expect(!FileManager.default.fileExists(atPath: place.database.path))
    }
}
