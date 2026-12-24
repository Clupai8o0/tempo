/// One logged set, placed in its session.
public struct ReplaySet: Sendable {
    public var id: String
    public var exercise: String
    public var seq: Int
    public var fact: SetFact

    public init(id: String, exercise: String, seq: Int, fact: SetFact) {
        self.id = id
        self.exercise = exercise
        self.seq = seq
        self.fact = fact
    }
}

/// One finished session to replay. A quiet session counts toward totals but is never judged.
public struct ReplaySession: Sendable {
    public var id: String
    public var localDay: LocalDay
    public var startedAt: Int64
    public var quiet: Bool
    public var sets: [ReplaySet]

    public init(id: String, localDay: LocalDay, startedAt: Int64, quiet: Bool, sets: [ReplaySet]) {
        self.id = id
        self.localDay = localDay
        self.startedAt = startedAt
        self.quiet = quiet
        self.sets = sets
    }
}

/// Totals for one session.
public struct SessionTotals: Sendable, Hashable, Codable {
    public var sets = 0
    public var reps = 0
    public var records = 0
    public var volumeKg = 0.0

    enum CodingKeys: String, CodingKey {
        case sets, reps, records, volumeKg = "volume_kg"
    }

    public init() {}
}

/// Totals across all sessions.
public struct ReplayTotals: Sendable, Hashable, Codable {
    public var sessions = 0
    public var sets = 0
    public var reps = 0
    public var records = 0
    public var volumeKg = 0.0

    enum CodingKeys: String, CodingKey {
        case sessions, sets, reps, records, volumeKg = "volume_kg"
    }

    public init() {}
}

/// Everything rebuilt from the logged sets.
public struct ReplayResult: Sendable, Hashable {
    /// Keyed by set id; only sets that were a best.
    public var setKinds: [String: [RecordKind]] = [:]
    /// Keyed by exercise; built from non-quiet sets.
    public var records: [String: LiftRecord] = [:]
    /// Keyed by exercise; loaded moves with a positive best only.
    public var heaviest: [String: Double] = [:]
    public var totals = ReplayTotals()
    /// Keyed by session id.
    public var sessionTotals: [String: SessionTotals] = [:]

    public init() {}
}

/// Rebuilds bests and totals by visiting every set in order.
public enum Replay {
    /// Sessions go by day then start time, sets by `seq`. A set of an unknown move counts but is not judged.
    public static func run(sessions: [ReplaySession], moves: [String: MoveTraits]) -> ReplayResult {
        var result = ReplayResult()
        let ordered = sessions.sorted { ($0.localDay.number, $0.startedAt) < ($1.localDay.number, $1.startedAt) }
        for session in ordered {
            var total = SessionTotals()
            for set in session.sets.sorted(by: { $0.seq < $1.seq }) {
                let move = moves[set.exercise]
                total.sets += 1
                if let move {
                    total.reps += move.hold ? 0 : set.fact.reps
                    total.volumeKg += Volume.kg(set.fact, move: move)
                } else {
                    total.reps += set.fact.reps
                }
                guard !session.quiet, let move else {
                    continue
                }
                let kinds = Records.judge(set.fact, move: move, against: result.records[set.exercise] ?? LiftRecord())
                if !kinds.isEmpty {
                    result.setKinds[set.id] = kinds
                    total.records += 1
                }
                result.records[set.exercise, default: LiftRecord()].add(set.fact)
            }
            result.sessionTotals[session.id] = total
            result.totals.sessions += 1
            result.totals.sets += total.sets
            result.totals.reps += total.reps
            result.totals.records += total.records
            result.totals.volumeKg += total.volumeKg
        }
        for (exercise, record) in result.records where moves[exercise]?.isLoaded == true && record.heaviestKg > 0 {
            result.heaviest[exercise] = record.heaviestKg
        }
        return result
    }
}
