import Foundation
import GRDB

extension Store {
    /// The whole app state the screens read, from one database read.
    public func snapshot(now: Date, zone: TimeZone) async throws -> Snapshot {
        let catalogue = catalogue
        return try await read { db in
            let today = LocalDay(now, in: zone)
            let person = try Self.person(db)
            let sessions = try Self.sessionRows(db)
            let food = try Self.foodSnapshot(db, now: now, zone: zone)
            return Snapshot(
                person: person, weekGoal: try Self.weekGoal(db), plans: try Self.plans(db),
                week: try Self.week(db), customMoves: try Self.customMoves(db), retiredMoves: try Self.retiredMoves(db),
                prefs: try Self.prefs(db), day: try Self.dayFlag(db, today: today), hurt: try Self.hurt(db, today: today),
                breakUntil: try Self.breakUntil(db), sessions: sessions, lifts: try Self.lifts(db),
                milestones: try Self.milestones(db),
                medals: try Self.medals(db, person: person, sessions: sessions, food: food, today: today),
                open: try Self.openWorkout(db),
                progress: try Self.progress(db, today: today, catalogue), food: food
            )
        }
    }

    private static func sessionRows(_ db: Database) throws -> [SessionRow] {
        let goals = try Cache.goals(db)
        let rows = try Row.fetchCursor(db, sql: """
            SELECT w.id, w.local_day, w.local_hour, w.started_at, w.ended_at, w.plan_id, COALESCE(w.plan_name, p.name), w.quiet, w.feel,
                t.exercises, t.sets, t.reps, t.volume_kg, t.records
            FROM session w JOIN session_total t ON t.session_id = w.id LEFT JOIN plan p ON p.id = w.plan_id
            WHERE w.ended_at IS NOT NULL AND w.deleted_at IS NULL
            ORDER BY w.local_day, w.started_at, w.id
            """)
        let decoder = JSONDecoder()
        var sessions: [SessionRow] = []
        while let row = try rows.next() {
            let day = try storedDay(row[1])
            let started: Int64 = row[3]
            let ended: Int64 = row[4]
            sessions.append(SessionRow(
                id: row[0], localDay: day, localHour: row[2],
                minutes: max(1, Int((Double(ended - started) / 60_000).rounded())), weekGoalThen: goals.week(of: day),
                planId: row[5], planName: row[6], quiet: row[7], feel: row[8],
                exercises: try ColumnJSON.value([String].self, row[9], with: decoder), sets: row[10], reps: row[11],
                volumeKg: row[12], records: row[13]
            ))
        }
        return sessions
    }

    private static func milestones(_ db: Database) throws -> [Milestone: LocalDay] {
        var met: [Milestone: LocalDay] = [:]
        for row in try Row.fetchAll(db, sql: "SELECT id, day FROM milestone") {
            if let milestone = Milestone(rawValue: row[0]) {
                met[milestone] = try storedDay(row[1])
            }
        }
        return met
    }

    /// The draft of the open session, or one remade from its set rows when the draft cannot be read.
    private static func openWorkout(_ db: Database) throws -> OpenWorkout? {
        guard let session = try SessionRecord.live.filter(Column("ended_at") == nil).fetchOne(db) else {
            return nil
        }
        let blob = try Data.fetchOne(
            db, sql: "SELECT json FROM session_draft WHERE session_id = ?", arguments: [session.id]
        )
        if let blob, let draft = try? JSONDecoder().decode(OpenWorkout.self, from: blob) {
            return draft
        }
        let rows = try SetRecord.live.filter(Column("session_id") == session.id)
            .order(Column("block"), Column("seq")).fetchAll(db)
        var blocks: [WorkoutBlock] = []
        var position: Int?
        for row in rows {
            if position != row.block || blocks.last?.exercise != row.exercise {
                position = row.block
                blocks.append(WorkoutBlock(id: "block-\(row.id)", exercise: row.exercise, sets: []))
            }
            blocks[blocks.count - 1].sets.append(DraftSet(
                id: row.id, weightKg: row.weightKg, reps: row.fact.reps, rpe: row.rpe, entered: row.entered,
                edited: true, doneSeq: row.seq, doneDay: try storedDay(row.localDay), doneAt: row.doneAt
            ))
        }
        let plan = try session.planId.flatMap { try PlanRow.fetchOne(db, key: $0) }
        return OpenWorkout(
            id: session.id, startedAt: Date(timeIntervalSince1970: Double(session.startedAt) / 1000),
            timeZone: session.timeZone, planId: session.planId, planName: session.planName ?? plan?.name, quiet: session.quiet,
            blocks: blocks, nextSeq: (rows.map(\.seq).max() ?? 0) + 1
        )
    }
}
