import Foundation
import GRDB

extension Store {
    private static let medalLiftSlugs = MedalTrack.allCases.flatMap(\.exercises).sorted()
    private static let medalLiftPlaceholders = Array(repeating: "?", count: medalLiftSlugs.count).joined(separator: ", ")

    /// Medal ladders worked out from the facts inside the snapshot's single read.
    static func medals(
        _ db: Database, person: Person?, sessions: [SessionRow], food: FoodSnapshot, today: LocalDay
    ) throws -> [MedalProgress] {
        let unit = person?.unit ?? .kg
        let latestKg = try latestWeighInKg(db, body: food.body, recent: food.weighIns)
        let counts = Medals.countsCheckIns(
            body: food.body, latestKg: latestKg, clinicianTarget: food.target?.setByClinician == true, today: today
        )
        let lifts = try medalLifts(db)
        let weighIns = counts ? try weighInDays(db) : []
        let medalSessions = sessions.map { MedalSession(day: $0.localDay, volumeKg: $0.volumeKg, records: $0.records) }
        return Medals.progress(
            lifts: lifts, sessions: medalSessions, weighInDays: weighIns, unit: unit, countsCheckIns: counts
        )
    }

    /// Heaviest live weighted rep set per finished non-quiet session and medal move, oldest first.
    private static func medalLifts(_ db: Database) throws -> [MedalLift] {
        try Row.fetchAll(db, sql: """
            SELECT w.local_day, s.exercise, MAX(s.weight_kg)
            FROM "set" s JOIN session w ON w.id = s.session_id
            WHERE s.exercise IN (\(medalLiftPlaceholders))
                AND s.deleted_at IS NULL AND s.reps >= 1 AND s.weight_kg > 0
                AND w.ended_at IS NOT NULL AND w.deleted_at IS NULL AND w.quiet = 0
            GROUP BY s.exercise, s.session_id
            ORDER BY w.local_day, w.started_at, w.id
            """, arguments: StatementArguments(medalLiftSlugs)
        ).map { MedalLift(day: try storedDay($0[0]), exercise: $0[1], kg: $0[2]) }
    }

    /// Every distinct day with a live weigh-in, all time, oldest first.
    private static func weighInDays(_ db: Database) throws -> [LocalDay] {
        try String.fetchAll(
            db, sql: "SELECT DISTINCT local_day FROM weigh_in WHERE deleted_at IS NULL ORDER BY local_day"
        ).map { try storedDay($0) }
    }

    /// Latest live weigh-in weight for BMI, checking past the 400-day snapshot window when needed.
    private static func latestWeighInKg(_ db: Database, body: BodyProfile?, recent: [WeighIn]) throws -> Double? {
        guard body != nil else {
            return nil
        }
        if let latest = recent.last {
            return latest.weightKg
        }
        return try Double.fetchOne(
            db, sql: "SELECT weight_kg FROM weigh_in WHERE deleted_at IS NULL ORDER BY measured_at DESC, id DESC LIMIT 1"
        )
    }
}
