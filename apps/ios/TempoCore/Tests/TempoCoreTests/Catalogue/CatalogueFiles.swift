import Foundation

/// Reads packages/catalog/v1 from the repo.
enum CatalogueFiles {
    static let v1: URL = {
        var url = URL(fileURLWithPath: #filePath)
        // Catalogue, TempoCoreTests, Tests, TempoCore, ios, apps and the file name.
        for _ in 0..<7 {
            url.deleteLastPathComponent()
        }
        return url.appendingPathComponent("packages/catalog/v1", isDirectory: true)
    }()

    struct File<In: Decodable & Sendable, Out: Decodable & Sendable>: Decodable {
        struct Case: Decodable, Sendable {
            let name: String
            let `in`: In
            let out: Out
        }

        let cases: [Case]
    }

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: v1.appendingPathComponent(name))
    }

    static func load<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        try JSONDecoder().decode(type, from: data(name))
    }
}
