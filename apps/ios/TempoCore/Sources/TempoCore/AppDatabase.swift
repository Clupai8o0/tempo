import Foundation
import GRDB

/// The one on-disk database. The schema arrives in Phase 6 (step F) from docs/22;
/// for now the migrator is empty so the app proves GRDB links, opens and migrates.
public final class AppDatabase: Sendable {
    public let writer: any DatabaseWriter

    public init(_ writer: any DatabaseWriter) throws {
        self.writer = writer
        try Self.migrator.migrate(writer)
    }

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif
        // Phase 6 registers "v1" here, built from docs/22-data-contract.md.
        return migrator
    }

    /// Opens (or creates) the database file in Application Support. Call off the main thread:
    /// opening is not part of the launch budget, so the first frame never waits on disk.
    public static func openOnDisk(fileManager: FileManager = .default) throws -> AppDatabase {
        let folder = try fileManager
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Database", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        var config = Configuration()
        config.label = "tempo"
        let pool = try DatabasePool(path: folder.appendingPathComponent("tempo.sqlite").path, configuration: config)
        return try AppDatabase(pool)
    }

    /// In-memory database for tests and previews.
    public static func inMemory() throws -> AppDatabase {
        try AppDatabase(DatabaseQueue())
    }

    /// SQLite version linked into the app; a cheap read that proves the connection works.
    public func sqliteVersion() throws -> String {
        try writer.read { db in
            try String.fetchOne(db, sql: "SELECT sqlite_version()") ?? "?"
        }
    }
}
