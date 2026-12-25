import Foundation
import GRDB

/// Everything derived from the facts (docs/22 "Cache"). It is always rebuilt whole: replaying 20,000
/// sets is cheap, and one path cannot drift from a second, incremental one.
enum Cache {
    private struct Session {
        var id: String
        var day: LocalDay
        var startedAt: Int64
        var quiet: Bool
        var feel: String
        var legacySets: Int?
        var legacyVolumeKg: Double?
        var sets: [Logged] = []
    }

    private struct Logged {
        var id: String
        var exercise: String
        var block: Int
        var seq: Int
        var fact: SetFact
    }

    private struct Lift {
        var sessions = 0
        var lastDay: LocalDay
        var lastSets: [SetFact] = []
        /// The newest session that had the move, which alone decides its bump.
        var newest: Int
    }

    /// Traits of the bundled moves and every move the person made. Removed ones stay, as their sets do.
    static func moves(_ db: Database, _ catalogue: Catalogue) throws -> [String: MoveTraits] {
        var moves = Dictionary(uniqueKeysWithValues: catalogue.moves.map { ($0.slug, $0.traits) })
        for row in try CustomMoveRow.fetchAll(db) {
            moves[row.slug] = row.value.traits
        }
        return moves
    }

    /// The weekly goals over time.
    struct Goals {
        fileprivate let changes: [(day: LocalDay, goal: Int)]

        /// The goal of the week a day is in: the newest change up to that Sunday, else the oldest, else 3.
        func week(of day: LocalDay) -> Int {
            on(day.weekStart + 6)
        }

        /// The goal as it stood on a day.
        func on(_ day: LocalDay) -> Int {
            (changes.last { $0.day <= day } ?? changes.first)?.goal ?? 3
        }
    }

    static func goals(_ db: Database) throws -> Goals {
        let changes = try GoalChangeRow.live.order(Column("local_day")).fetchAll(db).map {
            (day: try storedDay($0.localDay), goal: $0.weekGoal)
        }
        return Goals(changes: changes)
    }

    static func rebuild(_ db: Database, _ catalogue: Catalogue) throws {
        let sessions = try sessions(db)
        let moves = try moves(db, catalogue)
        let replay = Replay.run(
            sessions: sessions.map { session in
                ReplaySession(
                    id: session.id, localDay: session.day, startedAt: session.startedAt, quiet: session.quiet,
                    sets: session.sets.map { ReplaySet(id: $0.id, exercise: $0.exercise, seq: $0.seq, fact: $0.fact) }
                )
            },
            moves: moves
        )
        for table in ["session_total", "set_pr", "lift_record", "milestone", "next_bump"] {
            try db.execute(sql: "DELETE FROM \(table)")
        }
        let totals = try writeTotals(db, sessions, replay, moves)
        try writeLifts(db, sessions, replay)
        try writeMilestones(db, totals)
        try writeBumps(db, sessions, moves)
    }

    /// Finished sessions oldest first, each with its sets in tick order, in two reads.
    private static func sessions(_ db: Database) throws -> [Session] {
        var sessions: [Session] = []
        var index: [String: Int] = [:]
        let rows = try Row.fetchCursor(db, sql: """
            SELECT id, local_day, started_at, quiet, feel, legacy_sets, legacy_volume_kg FROM session
            WHERE ended_at IS NOT NULL AND deleted_at IS NULL ORDER BY local_day, started_at, id
            """)
        while let row = try rows.next() {
            let id: String = row[0]
            index[id] = sessions.count
            sessions.append(Session(
                id: id, day: try storedDay(row[1]), startedAt: row[2], quiet: row[3], feel: row[4] ?? "",
                legacySets: row[5], legacyVolumeKg: row[6]
            ))
        }
        let sets = try Row.fetchCursor(db, sql: """
            SELECT id, session_id, exercise, block, seq, weight_kg, COALESCE(reps, hold_seconds, 0), rpe FROM "set"
            WHERE deleted_at IS NULL ORDER BY seq, id
            """)
        while let row = try sets.next() {
            guard let at = index[row[1]] else {
                continue
            }
            sessions[at].sets.append(Logged(
                id: row[0], exercise: row[2], block: row[3], seq: row[4],
                fact: SetFact(weightKg: row[5], reps: row[6], rpe: row[7])
            ))
        }
        return sessions
    }

    private static func writeTotals(
        _ db: Database, _ sessions: [Session], _ replay: ReplayResult, _ moves: [String: MoveTraits]
    ) throws -> [MilestoneSession] {
        let goals = try goals(db)
        let insert = try db.cachedStatement(sql: "INSERT INTO session_total VALUES (?, ?, ?, ?, ?, ?)")
        var out: [MilestoneSession] = []
        for session in sessions {
            var seen: Set<String> = []
            let exercises = session.sets.map(\.exercise).filter { seen.insert($0).inserted }
            var total = replay.sessionTotals[session.id] ?? SessionTotals()
            if session.sets.isEmpty {
                total.sets = session.legacySets ?? 0
                total.volumeKg = session.legacyVolumeKg ?? 0
            }
            try insert.execute(arguments: [
                session.id, try ColumnJSON.text(exercises), total.sets, total.reps, total.volumeKg, total.records,
            ])
            // A goal raised after it was met takes nothing back, and one lowered later still counts.
            out.append(MilestoneSession(
                localDay: session.day, weekGoalThen: min(goals.on(session.day), goals.week(of: session.day)), exercises: exercises,
                volumeKg: total.volumeKg, records: total.records
            ))
        }
        let kinds = try db.cachedStatement(sql: "INSERT INTO set_pr VALUES (?, ?)")
        for (id, list) in replay.setKinds {
            try kinds.execute(arguments: [id, try ColumnJSON.text(list)])
        }
        return out
    }

    private static func writeLifts(_ db: Database, _ sessions: [Session], _ replay: ReplayResult) throws {
        var lifts: [String: Lift] = [:]
        for (position, session) in sessions.enumerated() {
            for (exercise, sets) in Dictionary(grouping: session.sets, by: \.exercise) {
                var lift = lifts[exercise] ?? Lift(lastDay: session.day, newest: position)
                lift.sessions += 1
                lift.lastDay = session.day
                lift.newest = position
                if !session.quiet {
                    lift.lastSets = sets.map(\.fact)
                }
                lifts[exercise] = lift
            }
        }
        let insert = try db.cachedStatement(sql: "INSERT INTO lift_record VALUES (?, ?, ?, ?, ?)")
        for (exercise, lift) in lifts {
            try insert.execute(arguments: [
                exercise, try ColumnJSON.text(replay.records[exercise] ?? LiftRecord()), lift.sessions,
                lift.lastDay.description, try ColumnJSON.text(lift.lastSets),
            ])
        }
    }

    /// The day each milestone was first met, replaying oldest first.
    private static func writeMilestones(_ db: Database, _ sessions: [MilestoneSession]) throws {
        guard let last = sessions.last else {
            return
        }
        var met: [Milestone: LocalDay] = [:]
        // What the whole history does not reach, no part of it did. A week's goal can change, so that one is always checked.
        var left = Milestone.allCases.filter {
            $0 == .weekgoal || Milestones.isMet($0, today: last.localDay, weekGoal: last.weekGoalThen, sessions: sessions)
        }
        var earlier: [MilestoneSession] = []
        earlier.reserveCapacity(sessions.count)
        for session in sessions where !left.isEmpty {
            earlier.append(session)
            left.removeAll { milestone in
                guard Milestones.isMet(milestone, today: session.localDay, weekGoal: session.weekGoalThen, sessions: earlier) else {
                    return false
                }
                met[milestone] = session.localDay
                return true
            }
        }
        let insert = try db.cachedStatement(sql: "INSERT INTO milestone VALUES (?, ?)")
        for (milestone, day) in met {
            try insert.execute(arguments: [milestone.rawValue, day.description])
        }
    }

    /// Each move's bump comes from the newest session that had it. A quiet one only uses the old bump up.
    private static func writeBumps(_ db: Database, _ sessions: [Session], _ moves: [String: MoveTraits]) throws {
        var newest: [String: Int] = [:]
        for (position, session) in sessions.enumerated() {
            for set in session.sets {
                newest[set.exercise] = position
            }
        }
        var steps: [String: Double] = [:]
        for row in try MovePrefRow.live.fetchAll(db) {
            steps[row.exercise] = row.weightStepKg
        }
        let insert = try db.cachedStatement(sql: "INSERT INTO next_bump VALUES (?, ?, ?)")
        for position in Set(newest.values) {
            let session = sessions[position]
            if session.quiet {
                continue
            }
            let blocks = blocks(session.sets)
            let bumps = Bumps.next(feel: session.feel, moves: moves, weightSteps: steps, blocks: blocks)
            // Without ratings only the "Easy" bump is left, which tells the two reasons apart.
            let unrated = blocks.map { block in
                BumpBlock(exercise: block.exercise, sets: block.sets.map { SetFact(weightKg: $0.weightKg, reps: $0.reps) })
            }
            let easy = Bumps.next(feel: session.feel, moves: moves, weightSteps: steps, blocks: unrated)
            for (exercise, kg) in bumps where newest[exercise] == position {
                try insert.execute(arguments: [exercise, kg, easy[exercise] == nil ? "rpe" : "easy"])
            }
        }
    }

    private static func blocks(_ sets: [Logged]) -> [BumpBlock] {
        let grouped = Dictionary(grouping: sets, by: \.block).sorted { $0.key < $1.key }
        return grouped.flatMap { _, sets in
            var order: [String] = []
            var byMove: [String: [SetFact]] = [:]
            for set in sets {
                if byMove[set.exercise] == nil {
                    order.append(set.exercise)
                }
                byMove[set.exercise, default: []].append(set.fact)
            }
            return order.map { BumpBlock(exercise: $0, sets: byMove[$0] ?? []) }
        }
    }
}
