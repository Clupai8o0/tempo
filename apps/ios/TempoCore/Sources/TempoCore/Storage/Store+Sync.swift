import Foundation
import GRDB

public struct SyncStatus: Sendable, Equatable {
    public let lastSyncedAt: Date?
    public let pending: Int
    public let refused: Int
}

struct SyncBinding: Hashable, Sendable {
    let account: String
    let generation: Int64
}

/// A push that never got an answer, and when a later push of the same row did.
struct LatePush<T: Codable>: Codable {
    let at: Int64
    let value: T
}

// More than one timed-out request can still commit against the same base revision.
enum SyncAttempts {
    static func adding<T: Codable & Equatable>(_ value: T, to previous: String?) throws -> String {
        guard let previous else {
            return try ColumnJSON.text(value)
        }
        var pending = try values(T.self, previous)
        if !pending.contains(value) {
            pending.append(value)
        }
        return try ColumnJSON.text(pending)
    }

    static func values<T: Codable>(_: T.Type, _ text: String?) throws -> [T] {
        guard let text else {
            return []
        }
        if text.first == "[" {
            return try ColumnJSON.value([T].self, text)
        }
        return [try ColumnJSON.value(T.self, text)]
    }
}

extension Store {
    public func bindAccount(id: String) async throws {
        try await database.writer.write { db in
            if let account = try String.fetchOne(db, sql: "SELECT account_id FROM sync_state") {
                guard account == id else {
                    throw StoreError.otherAccount
                }
                return
            }
            // Even signing back into the same account must invalidate replies from a wiped log.
            try db.execute(sql: "INSERT INTO sync_state(binding, account_id) VALUES (random(), ?)", arguments: [id])
            try Self.markAll(db)
        }
    }

    /// Only account deletion releases a profile. Signing out leaves the binding alone.
    public func unbindAccount() async throws {
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM sync_state; DELETE FROM sync_row; DELETE FROM sync_dirty")
            try Self.markAll(db)
        }
    }

    public func boundAccount() async throws -> String? {
        try await read { try String.fetchOne($0, sql: "SELECT account_id FROM sync_state") }
    }

    public func syncStatus() async throws -> SyncStatus {
        try await read { db in
            let last = try Int64.fetchOne(db, sql: "SELECT last_synced_at FROM sync_state")
            let refused = try Int.fetchOne(db, sql: """
                SELECT COUNT(*) FROM sync_row r LEFT JOIN sync_dirty d USING (table_name, id)
                WHERE r.problem IS NOT NULL AND d.n IS NULL
                """)
            return SyncStatus(
                lastSyncedAt: last.map { Date(timeIntervalSince1970: Double($0) / 1000) },
                pending: try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM sync_dirty") ?? 0,
                refused: refused ?? 0
            )
        }
    }

    private static func markAll(_ db: Database) throws {
        for table in Schema.trackedTables {
            try db.execute(sql: """
                INSERT INTO sync_dirty SELECT '\(table)', id, 1 FROM "\(table)" WHERE true
                ON CONFLICT(table_name, id) DO NOTHING
                """)
        }
    }

    func syncStart() async throws -> (binding: SyncBinding, cursor: Int64) {
        try await read { db in
            guard let state = try Row.fetchOne(db, sql: "SELECT account_id, binding, cursor FROM sync_state") else {
                throw StoreError.notFound
            }
            return (SyncBinding(account: state[0], generation: state[1]), state[2])
        }
    }

    /// A timed-out push can still be saved after a later one was acknowledged, but not this long after. Without a limit,
    /// the same value typed by a chat much later would pass for that push and be undone.
    func forgetAttempts(binding: SyncBinding, now: Date) async throws {
        try await database.writer.write { db in
            try Self.checkAccount(binding, db)
            try db.execute(sql: """
                UPDATE sync_row SET late = (
                    SELECT json_group_array(json(value)) FROM json_each(late) WHERE json_extract(value, '$.at') >= ?
                ) WHERE late IS NOT NULL
                """, arguments: [now.epochMilliseconds - 600_000])
        }
    }

    // A profile can be cleared or rebound while the transport is running.
    static func checkAccount(_ binding: SyncBinding, _ db: Database) throws {
        let account = try String.fetchOne(
            db, sql: "SELECT account_id FROM sync_state WHERE binding = ?", arguments: [binding.generation]
        )
        guard account == binding.account else {
            throw StoreError.otherAccount
        }
    }
}

struct SyncKey: Hashable, Sendable {
    let kind: SyncResult.Kind
    let id: String

    init(_ kind: SyncResult.Kind, _ id: String) {
        self.kind = kind
        self.id = id
    }

    var table: String { kind == .move ? "custom_move" : kind.rawValue }

    func clear(_ db: Database, ifUnchanged n: Int64? = nil) throws {
        let sql = "DELETE FROM sync_dirty WHERE table_name = ? AND id = ? AND (? IS NULL OR n = ?)"
        try db.cachedStatement(sql: sql).execute(arguments: [table, id, n, n])
    }

    /// `late` holds the earlier pushes that never got an answer.
    func accept(_ rev: Int64, _ db: Database, late: String? = nil) throws {
        // A no-op acknowledgement leaves older requests able to commit against the same base.
        try db.cachedStatement(sql: """
            INSERT INTO sync_row(table_name, id, rev) VALUES (?, ?, ?)
            ON CONFLICT(table_name, id) DO UPDATE SET rev = excluded.rev, sent = NULL, problem = NULL,
                late = CASE WHEN rev = excluded.rev THEN coalesce(?, late) END
            """).execute(arguments: [table, id, rev, late])
    }

    func refuse(_ reason: String, _ db: Database, n: Int64) throws {
        try clear(db, ifUnchanged: n)
        if db.changesCount > 0 {
            // Held back on the phone, so earlier pushes can still be saved.
            try db.cachedStatement(sql: """
                INSERT INTO sync_row(table_name, id, problem) VALUES (?, ?, ?)
                ON CONFLICT(table_name, id) DO UPDATE SET problem = excluded.problem,
                    sent = CASE WHEN excluded.problem IN ('workout_too_large', 'invalid_values') THEN sent END,
                    late = CASE WHEN excluded.problem IN ('workout_too_large', 'invalid_values') THEN late END
                """).execute(arguments: [table, id, reason])
        }
    }

    // The server refused these for a move it did not have yet.
    func retrySets(_ db: Database) throws {
        try db.execute(sql: """
            INSERT OR IGNORE INTO sync_dirty
            SELECT 'set', s.id, 1 FROM sync_row r JOIN "set" s ON s.id = r.id
            WHERE r.table_name = 'set' AND r.problem = 'unknown_exercise'
                AND s.exercise = (SELECT slug FROM custom_move WHERE id = ?)
            """, arguments: [id])
    }

    // A removal or a server correction can make the remaining changes fit in one batch.
    static func retryOversized(_ id: String, _ db: Database) throws {
        try db.execute(sql: """
            INSERT OR IGNORE INTO sync_dirty
            SELECT table_name, id, 1 FROM sync_row WHERE problem = 'workout_too_large' AND (
                (table_name = 'session' AND id = ?) OR
                (table_name = 'set' AND id IN (SELECT id FROM "set" WHERE session_id = ?))
            )
            """, arguments: [id, id])
    }
}
