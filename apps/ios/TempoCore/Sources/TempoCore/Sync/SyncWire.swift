import Foundation

public struct SyncPage: Codable, Sendable, Equatable {
    public var moves: [SyncRow<SyncMove>]
    public var workouts: [SyncWorkout]
    public var next: Int64
    public var more: Bool

    public init(moves: [SyncRow<SyncMove>] = [], workouts: [SyncWorkout] = [], next: Int64, more: Bool = false) {
        self.moves = moves
        self.workouts = workouts
        self.next = next
        self.more = more
    }
}

public struct SyncPush: Codable, Sendable, Equatable {
    public var moves: [SyncRow<SyncMove>]
    public var workouts: [SyncWorkout]

    public init(moves: [SyncRow<SyncMove>] = [], workouts: [SyncWorkout] = []) {
        self.moves = moves
        self.workouts = workouts
    }
}

public struct SyncWorkout: Codable, Sendable, Equatable {
    public var id: String
    public var session: SyncRow<SyncSession>?
    public var sets: [SyncRow<SyncSet>]

    public init(id: String, session: SyncRow<SyncSession>?, sets: [SyncRow<SyncSet>]) {
        self.id = id
        self.session = session
        self.sets = sets
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(session, forKey: .session)
        try c.encode(sets, forKey: .sets)
    }
}

/// The version shares the JSON object with the values but never participates in echo comparisons.
public struct SyncRow<Values: Codable & Sendable & Equatable>: Codable, Sendable, Equatable {
    public var values: Values
    public var rev: Int64?
    public var baseRev: Int64?

    enum CodingKeys: String, CodingKey {
        case rev, baseRev = "base_rev"
    }

    public init(_ values: Values, rev: Int64? = nil, baseRev: Int64? = nil) {
        self.values = values
        self.rev = rev
        self.baseRev = baseRev
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rev = try c.decodeIfPresent(Int64.self, forKey: .rev)
        baseRev = try c.decodeIfPresent(Int64.self, forKey: .baseRev)
        values = try Values(from: decoder)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        if let rev {
            try c.encode(rev, forKey: .rev)
        } else {
            try c.encode(baseRev, forKey: .baseRev)
        }
        try values.encode(to: encoder)
    }
}

public struct SyncMove: Codable, Sendable, Equatable {
    public var id: String
    public var deleted: Bool
    public var name: String
    public var muscle: String
    public var equipment: String
    public var baseKg: Decimal
    public var reps: Int
    public var hold: Bool
    public var assisted: Bool
    public var seated: Bool
    public var cues: [String]

    enum CodingKeys: String, CodingKey {
        case id, deleted, name, muscle, equipment, baseKg = "base_kg", reps, hold, assisted, seated, cues
    }

    public init(
        id: String, deleted: Bool = false, name: String, muscle: String, equipment: String,
        baseKg: Decimal, reps: Int, hold: Bool = false, assisted: Bool = false, seated: Bool = false, cues: [String] = []
    ) {
        self.id = id
        self.deleted = deleted
        self.name = name
        self.muscle = muscle
        self.equipment = equipment
        self.baseKg = baseKg
        self.reps = reps
        self.hold = hold
        self.assisted = assisted
        self.seated = seated
        self.cues = cues
    }
}

public struct SyncSession: Codable, Sendable, Equatable {
    public var id: String
    public var deleted: Bool
    public var startedAt: Int64
    public var endedAt: Int64
    public var timeZone: String?
    public var localDay: String?
    public var localHour: Int?
    public var title: String?
    public var quiet: Bool
    public var feel: String?
    public var source: String
    public var legacySets: Int?
    public var legacyVolumeKg: Decimal?
    public var notes: String?

    enum CodingKeys: String, CodingKey {
        case id, deleted, startedAt = "started_at", endedAt = "ended_at", timeZone = "time_zone"
        case localDay = "local_day", localHour = "local_hour", title, quiet, feel, source
        case legacySets = "legacy_sets", legacyVolumeKg = "legacy_volume_kg", notes
    }

    public init(
        id: String, deleted: Bool = false, startedAt: Int64, endedAt: Int64, timeZone: String? = nil,
        localDay: String? = nil, localHour: Int? = nil, title: String? = nil, quiet: Bool = false,
        feel: String? = nil, source: String, legacySets: Int? = nil, legacyVolumeKg: Decimal? = nil, notes: String? = nil
    ) {
        self.id = id
        self.deleted = deleted
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.timeZone = timeZone
        self.localDay = localDay
        self.localHour = localHour
        self.title = title
        self.quiet = quiet
        self.feel = feel
        self.source = source
        self.legacySets = legacySets
        self.legacyVolumeKg = legacyVolumeKg
        self.notes = notes
    }
}

public struct SyncSet: Codable, Sendable, Equatable {
    public var id: String
    public var deleted: Bool
    public var exercise: String
    public var block: Int
    public var seq: Int
    public var doneAt: Int64
    public var localDay: String?
    public var weightKg: Decimal
    public var reps: Int?
    public var holdSeconds: Int?
    public var rpe: Double?
    public var enteredWeight: Decimal?
    public var enteredUnit: WeightUnit?
    public var notes: String?
    public var setNumber: Int?

    enum CodingKeys: String, CodingKey {
        case id, deleted, exercise, block, seq, doneAt = "done_at", localDay = "local_day", weightKg = "weight_kg"
        case reps, holdSeconds = "hold_seconds", rpe, enteredWeight = "entered_weight", enteredUnit = "entered_unit"
        case notes, setNumber = "set_number"
    }

    public init(
        id: String, deleted: Bool = false, exercise: String, block: Int, seq: Int, doneAt: Int64, localDay: String? = nil,
        weightKg: Decimal, reps: Int? = nil, holdSeconds: Int? = nil, rpe: Double? = nil,
        enteredWeight: Decimal? = nil, enteredUnit: WeightUnit? = nil, notes: String? = nil, setNumber: Int? = nil
    ) {
        self.id = id
        self.deleted = deleted
        self.exercise = exercise
        self.block = block
        self.seq = seq
        self.doneAt = doneAt
        self.localDay = localDay
        self.weightKg = weightKg
        self.reps = reps
        self.holdSeconds = holdSeconds
        self.rpe = rpe
        self.enteredWeight = enteredWeight
        self.enteredUnit = enteredUnit
        self.notes = notes
        self.setNumber = setNumber
    }
}

public struct SyncPushResult: Codable, Sendable, Equatable {
    public var results: [SyncResult]

    public init(results: [SyncResult]) {
        self.results = results
    }
}

public struct SyncResult: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable {
        case move, session, set
    }

    public enum Status: String, Codable, Sendable {
        case ok, conflict, rejected
    }

    public var kind: Kind
    public var id: String
    public var status: Status
    public var rev: Int64?
    public var reason: String?

    public init(kind: Kind, id: String, status: Status, rev: Int64? = nil, reason: String? = nil) {
        self.kind = kind
        self.id = id
        self.status = status
        self.rev = rev
        self.reason = reason
    }
}
