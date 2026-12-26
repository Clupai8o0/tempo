import Foundation
import GRDB

/// Why the store refused a call.
public enum StoreError: Error, Sendable, Hashable {
    /// A write before `createPerson`.
    case noPerson
    /// The phone already has its one person.
    case personExists
    /// This profile already belongs to another account.
    case otherAccount
    /// No live row with that id.
    case notFound
    case weightOutOfRange
    /// A session cannot finish with no ticked set.
    case nothingLogged
    /// A stored value that cannot be read back.
    case corrupt(String)
}

/// Every read and write the app makes. Screens get plain values, never rows.
public struct Store: Sendable {
    let database: AppDatabase
    public let catalogue: Catalogue
    let ids = IdSource()

    public init(database: AppDatabase, catalogue: Catalogue) {
        self.database = database
        self.catalogue = catalogue
    }

    /// A new row id, for values the app builds itself (a person, a plan, its lines).
    public func newId(now: Date) -> String {
        ids.next(at: now)
    }

    func read<T: Sendable>(_ body: @escaping @Sendable (Database) throws -> T) async throws -> T {
        try await database.writer.read(body)
    }

    /// One transaction for the phone's person. `owner` is only given when that person is being made.
    func write<T: Sendable>(
        now: Date, owner: String? = nil, _ body: @escaping @Sendable (Write) throws -> T
    ) async throws -> T {
        let ids = ids
        return try await database.writer.write { db in
            guard let owner = try owner ?? PersonRow.live.fetchOne(db)?.ownerId else {
                throw StoreError.noPerson
            }
            return try body(Write(db: db, owner: owner, now: now, ids: ids))
        }
    }
}

/// What a write needs: the database, who owns the rows, and the time to stamp them with.
struct Write {
    let db: Database
    let owner: String
    let now: Date
    let ids: IdSource

    func newId() -> String {
        ids.next(at: now)
    }

    /// Inserts, or updates by id keeping who made the row and when. A deleted row comes back.
    func put<Row: SyncedRow>(_ row: Row, deleted: Bool = false) throws {
        var row = row
        row.updatedAt = now.epochMilliseconds
        row.deletedAt = deleted ? row.updatedAt : nil
        if let old = try Row.fetchOne(db, key: row.id) {
            row.ownerId = old.ownerId
            row.createdBy = old.createdBy
            row.createdAt = old.createdAt
            try row.update(db)
        } else {
            row.ownerId = owner
            row.createdBy = owner
            row.createdAt = row.updatedAt
            try row.insert(db)
        }
    }

    /// Soft deletes the live rows matching a condition.
    func delete<Row: SyncedRow>(_: Row.Type, where condition: some SQLSpecificExpressible) throws {
        let ms = now.epochMilliseconds
        try Row.live.filter(condition).updateAll(db, [
            Column("deleted_at").set(to: ms), Column("updated_at").set(to: ms),
        ])
    }

    /// Soft deletes one row, or brings it back.
    func setDeleted<Row: SyncedRow>(_: Row.Type, id: String, _ deleted: Bool) throws {
        let ms = now.epochMilliseconds
        let changed = try Row.filter(Column("id") == id).updateAll(db, [
            Column("deleted_at").set(to: deleted ? ms : nil), Column("updated_at").set(to: ms),
        ])
        if changed == 0 {
            throw StoreError.notFound
        }
    }
}
