import Foundation
import Testing

/// Reads the shared fixtures (packages/fixtures/v1) from the repo. Phase 5 replays each case
/// through the Swift rules; for now this proves the path and that every file matches the manifest.
enum Fixtures {
    static let v1: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // TempoCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // TempoCore
        .deletingLastPathComponent()  // ios
        .deletingLastPathComponent()  // apps
        .deletingLastPathComponent()  // repo root
        .appendingPathComponent("packages/fixtures/v1", isDirectory: true)

    struct Manifest: Decodable {
        let version: Int
        let files: [String: Int]
    }

    struct File: Decodable {
        let fn: String
        let version: Int
        let cases: [Case]
    }

    struct Case: Decodable {
        let name: String
    }

    static func load<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        let data = try Data(contentsOf: v1.appendingPathComponent(name))
        return try JSONDecoder().decode(type, from: data)
    }
}

@Suite("Fixtures v1")
struct FixturesTests {
    @Test("Every fixture file matches the manifest's case count")
    func manifestCounts() throws {
        let manifest = try Fixtures.load(Fixtures.Manifest.self, "manifest.json")
        #expect(manifest.version == 1)
        #expect(manifest.files.count == 12)
        var total = 0
        for (name, count) in manifest.files.sorted(by: { $0.key < $1.key }) {
            let file = try Fixtures.load(Fixtures.File.self, name)
            #expect(file.version == 1, "\(name)")
            #expect(file.cases.count == count, "\(name)")
            #expect(Set(file.cases.map(\.name)).count == count, "duplicate case names in \(name)")
            total += file.cases.count
        }
        #expect(total == 1225)
    }
}
