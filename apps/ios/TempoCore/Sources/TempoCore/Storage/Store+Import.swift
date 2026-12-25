import Foundation
import GRDB

extension Store {
    /// Adds the current profile's history from an Android backup, or from one profile's export.
    /// Returns how many sessions were new; importing the same file again adds none.
    @discardableResult
    public func importAndroid(_ data: Data, now: Date, zone: TimeZone) async throws -> Int {
        let backup: AndroidBackup
        do {
            backup = try AndroidBackup(data)
        } catch {
            throw StoreError.corrupt("Android backup")
        }
        let catalogue = catalogue
        return try await write(now: now) { write in
            var importer = AndroidImport(backup: backup, zone: zone, write: write, catalogue: catalogue)
            let added = try importer.sessions()
            try importer.goals()
            try Cache.rebuild(write.db, catalogue)
            return added
        }
    }
}

/// The parts of Android's saved state that an import reads. Anything may be missing.
private struct AndroidBackup: Sendable {
    struct State: Decodable {
        var current: String?
        var profiles: [Profile]
        var custom: [Exercise]?
    }

    struct Profile: Decodable, Sendable {
        var id: String?
        var history: [Session]?
    }

    struct Session: Decodable, Sendable {
        var date: String?
        var ex: [String]?
        var sets: Int?
        var volume: Double?
        var hour: Int?
        var goal: Int?
        var mins: Int?
        var feel: String?
        var lifts: [String: [LiftSet]]?
        var quiet: Bool?
    }

    struct LiftSet: Decodable, Sendable {
        var w: Double?
        var r: Int?
        var rpe: Double?
    }

    struct Exercise: Decodable, Sendable {
        var id: String
        var name: String?
        var muscle: String?
        var equip: String?
        var base: Double?
        var reps: Int?
        var cues: [String]?
        var hold: Bool?
        var assisted: Bool?
    }

    var profile: Profile
    var custom: [String: Exercise]

    init(_ data: Data) throws {
        let decoder = JSONDecoder()
        if let state = try? decoder.decode(State.self, from: data) {
            // With several people in the file, a guess could bring in someone else's training.
            let only = state.current == nil || state.profiles.count == 1 ? state.profiles.first : nil
            guard let current = state.profiles.first(where: { $0.id == state.current }) ?? only else {
                throw StoreError.notFound
            }
            profile = current
            custom = Dictionary((state.custom ?? []).map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
            return
        }
        profile = try decoder.decode(Profile.self, from: data)
        // Every object decodes as an empty profile, so ask for the one thing a profile export has.
        guard profile.history != nil else {
            throw StoreError.notFound
        }
        custom = [:]
    }
}

private struct AndroidImport {
    /// Fixed, so the same backup always makes the same ids.
    private static let namespace = UUID(uuidString: "6f0c1d52-8a4e-4c1b-9d7a-2e5b3f9c4a10")!

    let backup: AndroidBackup
    let zone: TimeZone
    let write: Write
    let catalogue: Catalogue
    /// Android id to slug and whether it is a hold.
    private var moves: [String: (slug: String, hold: Bool)] = [:]

    init(backup: AndroidBackup, zone: TimeZone, write: Write, catalogue: Catalogue) {
        self.backup = backup
        self.zone = zone
        self.write = write
        self.catalogue = catalogue
    }

    private var profileId: String {
        backup.profile.id ?? ""
    }

    private func id(_ name: String) -> String {
        Ids.v5(namespace: Self.namespace, name: "\(profileId)/\(name)")
    }

    /// A damaged file can hold any number, and a huge one would overflow the sums made from it.
    private static func held(_ value: Int?, to most: Int) -> Int {
        min(max(0, value ?? 0), most)
    }

    mutating func sessions() throws -> Int {
        var added = 0
        for (position, session) in (backup.profile.history ?? []).enumerated() {
            guard let day = session.date.flatMap(LocalDay.init) else {
                continue
            }
            let sessionId = id("\(position)")
            // A removed session counts as imported too, so it never comes back.
            if try SessionRecord.fetchOne(write.db, key: sessionId) != nil {
                continue
            }
            try add(session, id: sessionId, position: position, day: day)
            added += 1
        }
        return added
    }

    private mutating func add(_ session: AndroidBackup.Session, id sessionId: String, position: Int, day: LocalDay) throws {
        let hour = min(max(session.hour ?? 12, 0), 23)
        let started = try start(of: day, hour: hour)
        // A set with no reps was never done, and would only skew what comes after it.
        let lifts = (session.lifts ?? [:]).mapValues { $0.filter { ($0.r ?? 0) > 0 } }.filter { !$0.value.isEmpty }
        try write.put(SessionRecord(
            id: sessionId, startedAt: started, endedAt: started + Int64(Self.held(session.mins, to: 24 * 60)) * 60_000,
            timeZone: zone.identifier, localDay: day.description, localHour: hour, quiet: session.quiet ?? false,
            feel: session.feel, source: "import",
            legacySets: lifts.isEmpty ? Self.held(session.sets, to: 1000) : nil,
            legacyVolumeKg: lifts.isEmpty ? min(max(0, session.volume ?? 0), 10_000_000) : nil
        ))
        // `ex` keeps the order the moves were done in; a JSON object does not.
        var order: [String] = []
        for move in (session.ex ?? []) + lifts.keys.sorted() where lifts[move] != nil && !order.contains(move) {
            order.append(move)
        }
        var seq = 0
        for (block, androidId) in order.enumerated() {
            let move = try self.move(androidId)
            for (index, set) in (lifts[androidId] ?? []).enumerated() {
                seq += 1
                var row = SetRecord(
                    id: id("\(position)/\(androidId)/\(index)"), sessionId: sessionId, exercise: move.slug,
                    block: block, seq: seq, doneAt: started, localDay: day.description,
                    weightKg: min(max(0, set.w ?? 0), 10_000), rpe: storedRpe(set.rpe)
                )
                row.setCount(Self.held(set.r, to: 100_000), hold: move.hold)
                try write.put(row)
            }
        }
    }

    private func start(of day: LocalDay, hour: Int) throws -> Int64 {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let (year, month, dayOfMonth) = day.ymd
        let parts = DateComponents(year: year, month: month, day: dayOfMonth, hour: hour)
        guard let date = calendar.date(from: parts) else {
            throw StoreError.corrupt("day \(day)")
        }
        return date.epochMilliseconds
    }

    /// The catalogue move for an Android id, else a custom move made once for it.
    private mutating func move(_ androidId: String) throws -> (slug: String, hold: Bool) {
        if let known = moves[androidId] {
            return known
        }
        let found: (slug: String, hold: Bool)
        if let slug = Catalogue.androidIds[androidId] {
            found = (slug, catalogue[slug]?.hold ?? (slug == "plank"))
        } else if let move = catalogue[androidId] {
            found = (move.slug, move.hold)
        } else {
            found = try custom(androidId)
        }
        moves[androidId] = found
        return found
    }

    private func custom(_ androidId: String) throws -> (slug: String, hold: Bool) {
        let rowId = id("move/\(androidId)")
        let slug = "custom-\(rowId)"
        if let row = try CustomMoveRow.fetchOne(write.db, key: rowId) {
            return (slug, row.hold)
        }
        let saved = backup.custom[androidId]
        // With no definition in the file, it is named after its id and counts as loaded.
        let move = Move(
            slug: slug, name: saved?.name ?? androidId, muscle: saved?.muscle ?? "", equipment: saved?.equip ?? "Other",
            hold: saved?.hold ?? false, reps: max(0, saved?.reps ?? 10), baseKg: max(0, saved?.base ?? 2.5),
            assisted: saved?.assisted ?? false, cues: saved?.cues ?? []
        )
        try write.put(CustomMoveRow(id: rowId, slug: slug, move: move))
        return (slug, move.hold)
    }

    /// A goal change wherever the stored goal differs from the one before, dated that week's Monday.
    func goals() throws {
        let history = (backup.profile.history ?? []).compactMap { session in
            session.date.flatMap(LocalDay.init).map { (day: $0, goal: session.goal) }
        }
        var changes: [LocalDay: Int] = [:]
        var last: Int?
        for entry in history.sorted(by: { $0.day < $1.day }) {
            guard let goal = entry.goal, (1...7).contains(goal), goal != last else {
                continue
            }
            changes[entry.day.weekStart] = goal
            last = goal
        }
        for (day, goal) in changes.sorted(by: { $0.key < $1.key }) {
            let rowId = id("goal/\(day)")
            let taken = try GoalChangeRow.live.filter(Column("local_day") == day.description).fetchCount(write.db) > 0
            if try !taken && GoalChangeRow.fetchOne(write.db, key: rowId) == nil {
                try write.put(GoalChangeRow(id: rowId, localDay: day.description, weekGoal: goal))
            }
        }
    }
}
