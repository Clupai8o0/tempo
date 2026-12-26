import Foundation
import GRDB

extension Store {
    /// What a live session needs to know about each move. Unknown slugs are left out.
    public func facts(for slugs: [String], day: LocalDay) async throws -> [String: MoveFacts] {
        let catalogue = catalogue
        return try await read { try Self.facts($0, slugs, catalogue) }
    }

    /// One session's sets in tick order, with the bests they were.
    public func session(id: String) async throws -> [LoggedSet] {
        try await read { db in
            try Self.loggedSets(db, where: "s.session_id = ?", order: "s.seq, s.id", arguments: [id]).map(\.set)
        }
    }

    /// One move's finished sessions, oldest first.
    public func lift(slug: String) async throws -> [LiftSession] {
        try await read { db in
            let rows = try Self.loggedSets(
                db, where: "s.exercise = ? AND w.ended_at IS NOT NULL", order: "w.local_day, w.started_at, w.id, s.seq",
                arguments: [slug]
            )
            var sessions: [LiftSession] = []
            for row in rows {
                if sessions.last?.id != row.set.sessionId {
                    sessions.append(LiftSession(
                        id: row.set.sessionId, localDay: try storedDay(row.day), quiet: row.quiet, sets: []
                    ))
                }
                sessions[sessions.count - 1].sets.append(row.set)
            }
            return sessions
        }
    }

    private static func loggedSets(
        _ db: Database, where condition: String, order: String, arguments: StatementArguments
    ) throws -> [(set: LoggedSet, day: String, quiet: Bool)] {
        let rows = try Row.fetchAll(db, sql: """
            SELECT s.id, s.session_id, s.exercise, s.block, s.weight_kg, COALESCE(s.reps, s.hold_seconds, 0), s.rpe,
                s.entered_weight, s.entered_unit, p.kinds, w.local_day, w.quiet
            FROM "set" s JOIN session w ON w.id = s.session_id LEFT JOIN set_pr p ON p.set_id = s.id
            WHERE s.deleted_at IS NULL AND w.deleted_at IS NULL AND \(condition)
            ORDER BY \(order)
            """, arguments: arguments)
        let decoder = JSONDecoder()
        return try rows.map { row in
            let weight: Double? = row[7]
            let unit = (row[8] as String?).flatMap(WeightUnit.init(rawValue:))
            let entered = weight.flatMap { value in unit.map { EnteredWeight(value: value, unit: $0) } }
            let kinds = try (row[9] as String?).map { try ColumnJSON.value([RecordKind].self, $0, with: decoder) }
            let set = LoggedSet(
                id: row[0], sessionId: row[1], exercise: row[2], block: row[3],
                fact: SetFact(weightKg: row[4], reps: row[5], rpe: row[6]), entered: entered, records: kinds ?? []
            )
            return (set, row[10], row[11])
        }
    }

    /// Every cached move, or only the ones asked for.
    static func lifts(_ db: Database, only slugs: [String]? = nil) throws -> [String: LiftRow] {
        var sql = """
            SELECT l.exercise, l.record, l.sessions, l.last_day, l.last_sets, b.kg, b.why
            FROM lift_record l LEFT JOIN next_bump b ON b.exercise = l.exercise
            """
        if let slugs {
            sql += " WHERE l.exercise IN (\(placeholders(slugs.count)))"
        }
        let rows = try Row.fetchCursor(db, sql: sql, arguments: StatementArguments(slugs ?? []))
        let decoder = JSONDecoder()
        var lifts: [String: LiftRow] = [:]
        while let row = try rows.next() {
            lifts[row[0]] = LiftRow(
                record: try ColumnJSON.value(LiftRecord.self, row[1], with: decoder), sessions: row[2],
                lastDay: try storedDay(row[3]),
                lastSets: try ColumnJSON.value([SetFact].self, row[4], with: decoder), bumpKg: row[5], bumpWhy: row[6]
            )
        }
        return lifts
    }

    private static func facts(_ db: Database, _ slugs: [String], _ catalogue: Catalogue) throws -> [String: MoveFacts] {
        let wanted = Array(Set(slugs))
        var moves: [String: MoveTraits] = [:]
        for slug in wanted {
            moves[slug] = catalogue[slug]?.traits
        }
        for row in try CustomMoveRow.filter(wanted.contains(Column("slug"))).fetchAll(db) {
            moves[row.slug] = row.value.traits
        }
        let lifts = try lifts(db, only: wanted)
        let prefs = try MovePrefRow.live.filter(wanted.contains(Column("exercise"))).fetchAll(db)
        let pref = Dictionary(uniqueKeysWithValues: prefs.map { ($0.exercise, $0.value) })
        return Dictionary(uniqueKeysWithValues: moves.map { slug, move in
            let lift = lifts[slug]
            let record = lift?.record ?? LiftRecord()
            return (slug, MoveFacts(
                move: move, record: record, lastSets: lift?.lastSets ?? [],
                bestKg: move.isLoaded && record.heaviestKg > 0 ? record.heaviestKg : nil, bumpKg: lift?.bumpKg,
                bumpWhy: lift?.bumpWhy, weightStepKg: pref[slug]?.weightStepKg, restSeconds: pref[slug]?.restSeconds,
                machine: pref[slug]?.machine
            ))
        })
    }
}
