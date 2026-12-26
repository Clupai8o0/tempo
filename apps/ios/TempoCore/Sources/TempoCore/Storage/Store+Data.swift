import Foundation
import GRDB

extension Store {
    /// Every live synced row as one JSON file the person can keep. A workout still going is not in it yet.
    /// A deleted move of their own stays in, marked as deleted, while a set or a plan in the file still names it.
    public func exportJSON(now: Date) async throws -> Data {
        let tables = try await read { db in
            var tables: [String: ExportValue] = [:]
            for name in Schema.syncedTables {
                let kept = switch name {
                case "session": "deleted_at IS NULL AND ended_at IS NOT NULL"
                case "set": Self.exportedSets
                case "custom_move":
                    """
                    deleted_at IS NULL OR slug IN (SELECT exercise FROM "set" WHERE \(Self.exportedSets))
                        OR slug IN (SELECT exercise FROM plan_item WHERE deleted_at IS NULL)
                    """
                default: "deleted_at IS NULL"
                }
                let rows = try Row.fetchAll(db, sql: "SELECT * FROM \"\(name)\" WHERE \(kept) ORDER BY id")
                tables[name] = .array(try rows.map(Self.exportRow))
            }
            return tables
        }
        let file = ExportValue.object([
            "app": .string("tempo"), "version": .int(1), "exported_at": .int(now.epochMilliseconds),
            "tables": .object(tables),
        ])
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(file)
    }

    /// Empties every table, then rewrites the file so nothing deleted stays on disk.
    public func deleteEverything() async throws {
        // A barrier, so no save slips in between and no reader keeps the old pages alive.
        try await database.writer.barrierWriteWithoutTransaction { db in
            // Wipes each page as it is freed, in case there is no room to rewrite the file below.
            _ = try Row.fetchAll(db, sql: "PRAGMA secure_delete = ON")
            try db.inTransaction {
                for name in Schema.localTables + Schema.syncedTables + Schema.syncTables {
                    try db.execute(sql: "DELETE FROM \"\(name)\"")
                }
                return .commit
            }
            // It is all gone by now, so a full disk must not report that nothing was deleted.
            try? db.execute(sql: "VACUUM")
            // The write-ahead log still holds the old pages until it is truncated.
            _ = try? Row.fetchAll(db, sql: "PRAGMA wal_checkpoint(TRUNCATE)")
        }
    }

    private static let exportedSets = "deleted_at IS NULL AND session_id IN (SELECT id FROM session WHERE ended_at IS NOT NULL)"
    private static let jsonColumns: Set<String> = ["kit", "cues", "extra_moves", "items", "questions", "answers", "machine"]
    private static let flagColumns: Set<String> = [
        "ask_rpe", "easy", "hold", "assisted", "seated", "quiet", "set_by_clinician", "has_photo", "no_auto_target",
    ]

    private static func exportRow(_ row: Row) throws -> ExportValue {
        var object: [String: ExportValue] = [:]
        for (column, stored) in row {
            object[column] = try exportValue(stored, column: column)
        }
        return .object(object)
    }

    private static func exportValue(_ stored: DatabaseValue, column: String) throws -> ExportValue {
        switch stored.storage {
        case .null: .null
        case .int64(let value): flagColumns.contains(column) ? .bool(value != 0) : .int(value)
        case .double(let value): .double(value)
        case .string(let value):
            jsonColumns.contains(column) ? try JSONDecoder().decode(ExportValue.self, from: Data(value.utf8)) : .string(value)
        case .blob(let value): .string(value.base64EncodedString())
        }
    }
}

/// Any JSON value.
private enum ExportValue: Codable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([ExportValue])
    case object([String: ExportValue])

    init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let value = try? c.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? c.decode(Int64.self) {
            self = .int(value)
        } else if let value = try? c.decode(Double.self) {
            self = .double(value)
        } else if let value = try? c.decode(String.self) {
            self = .string(value)
        } else if let value = try? c.decode([ExportValue].self) {
            self = .array(value)
        } else {
            self = .object(try c.decode([String: ExportValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let value): try c.encode(value)
        case .int(let value): try c.encode(value)
        case .double(let value): try c.encode(value)
        case .string(let value): try c.encode(value)
        case .array(let value): try c.encode(value)
        case .object(let value): try c.encode(value)
        }
    }
}
