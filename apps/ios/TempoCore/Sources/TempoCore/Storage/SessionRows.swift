import Foundation
import GRDB

struct SessionRecord: SyncedRow, Equatable {
    static let databaseTableName = "session"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var startedAt: Int64
    var endedAt: Int64?
    var timeZone: String
    var localDay: String
    var localHour: Int
    var planId: String?
    /// What the plan was called then. A ready-made session has a name and no plan.
    var planName: String?
    var quiet: Bool
    var feel: String?
    var source: String
    var legacySets: Int?
    var legacyVolumeKg: Double?
    var notes: String?

    /// Sessions that are over and not removed: the only ones that count.
    static var finished: QueryInterfaceRequest<Self> {
        live.filter(Column("ended_at") != nil)
    }
}

struct SetRecord: SyncedRow, Equatable {
    static let databaseTableName = "set"
    var id: String
    var ownerId = ""
    var createdBy = ""
    var createdAt: Int64 = 0
    var updatedAt: Int64 = 0
    var deletedAt: Int64?
    var sessionId: String
    var exercise: String
    var block: Int
    var seq: Int
    var doneAt: Int64
    var localDay: String
    var weightKg: Double
    var reps: Int?
    var holdSeconds: Int?
    var rpe: Double?
    var enteredWeight: Double?
    var enteredUnit: WeightUnit?
    var notes: String?

    /// A hold keeps its number as seconds, every other move as reps.
    mutating func setCount(_ count: Int, hold: Bool) {
        reps = hold ? nil : max(0, count)
        holdSeconds = hold ? max(0, count) : nil
    }

    var fact: SetFact {
        SetFact(weightKg: weightKg, reps: reps ?? holdSeconds ?? 0, rpe: rpe)
    }

    var entered: EnteredWeight? {
        guard let enteredWeight, let enteredUnit else {
            return nil
        }
        return EnteredWeight(value: enteredWeight, unit: enteredUnit)
    }
}

/// A rating the table will take: a half step from 1 to 10, or nothing.
func storedRpe(_ rpe: Double?) -> Double? {
    guard let rpe, rpe.isFinite else {
        return nil
    }
    return Rpe.snap(rpe)
}

/// JSON for the database's own columns. Sorted keys, so the same value is always the same text.
enum ColumnJSON {
    static func text(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    static func value<T: Decodable>(_: T.Type, _ text: String, with decoder: JSONDecoder = JSONDecoder()) throws -> T {
        try decoder.decode(T.self, from: Data(text.utf8))
    }
}

/// `?, ?, ?` for an `IN` list.
func placeholders(_ count: Int) -> String {
    Array(repeating: "?", count: count).joined(separator: ", ")
}
