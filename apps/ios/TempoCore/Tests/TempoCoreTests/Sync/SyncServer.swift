import Foundation
import Testing
@testable import TempoCore

/// A single account. A workout's place in the stream follows its latest row.
actor SyncServer: SyncTransport {
    enum Failure: Error {
        case lostReply
    }

    private var revision: Int64 = 0
    private var moves: [String: SyncRow<SyncMove>] = [:]
    private var sessions: [String: SyncRow<SyncSession>] = [:]
    private var sets: [String: [String: SyncRow<SyncSet>]] = [:]
    private var loseReply = false
    private var alwaysConflict = false
    private var beforePush: (@Sendable () async throws -> Void)?
    private var beforePull: (@Sendable (Int64) async throws -> Void)?
    private(set) var pushes: [SyncPush] = []
    private(set) var pulls: [Int64] = []

    func loseNextReply() {
        loseReply = true
    }

    func conflictForever() {
        alwaysConflict = true
    }

    func duringPush(_ body: @escaping @Sendable () async throws -> Void) {
        beforePush = body
    }

    func duringPull(_ body: @escaping @Sendable (Int64) async throws -> Void) {
        beforePull = body
    }

    func chat(_ session: SyncSession, _ rows: [SyncSet]) {
        revision += 1
        sessions[session.id] = SyncRow(session, rev: revision)
        for row in rows {
            revision += 1
            sets[session.id, default: [:]][row.id] = SyncRow(row, rev: revision)
        }
    }

    /// A chat's set moves the end of its workout, which is worked out on reading, and not the workout's own version.
    func chatSet(_ session: String, _ row: SyncSet) {
        revision += 1
        sets[session, default: [:]][row.id] = SyncRow(row, rev: revision)
        if let end = sessions[session]?.values.endedAt, row.doneAt > end {
            sessions[session]?.values.endedAt = row.doneAt
        }
    }

    func rename(_ session: String, _ title: String) {
        revision += 1
        sessions[session]?.values.title = title
        sessions[session]?.rev = revision
    }

    func renameMove(_ name: String) {
        revision += 1
        for id in moves.keys {
            moves[id]?.values.name = name
            moves[id]?.rev = revision
        }
    }

    func editSet(_ session: String, _ id: String, _ edit: @Sendable (inout SyncSet) -> Void) throws {
        var row = try #require(sets[session]?[id])
        edit(&row.values)
        revision += 1
        row.rev = revision
        sets[session]?[id] = row
    }

    func pull(after: Int64, limit: Int) async throws -> SyncPage {
        pulls.append(after)
        try await beforePull?(after)
        var stream: [(rev: Int64, id: String, move: Bool)] = []
        for (id, move) in moves where (move.rev ?? 0) > after {
            stream.append((move.rev ?? 0, id, true))
        }
        for (id, row) in sessions {
            let children = sets[id] ?? [:]
            if children.isEmpty && row.values.legacySets == nil && row.values.legacyVolumeKg == nil {
                continue
            }
            let rev = max(row.rev ?? 0, children.values.compactMap(\.rev).max() ?? 0)
            if rev > after {
                stream.append((rev, id, false))
            }
        }
        let page = stream.sorted { $0.rev < $1.rev }.prefix(limit)
        var include = Set(page.filter(\.move).map(\.id))
        var workouts: [SyncWorkout] = []
        for item in page where !item.move {
            let rows = (sets[item.id] ?? [:]).values.sorted { $0.values.seq < $1.values.seq }
            for set in rows where set.values.exercise.hasPrefix("custom-") {
                include.insert(String(set.values.exercise.dropFirst(7)))
            }
            workouts.append(SyncWorkout(id: item.id, session: sessions[item.id], sets: rows))
        }
        return try roundTrip(SyncPage(
            moves: include.sorted().compactMap { moves[$0] }, workouts: workouts,
            next: page.last?.rev ?? after, more: page.count < stream.count
        ))
    }

    func push(_ request: SyncPush) async throws -> SyncPushResult {
        let body = try roundTrip(request)
        pushes.append(body)
        let action = beforePush
        beforePush = nil
        try await action?()
        var results: [SyncResult] = []
        for move in body.moves {
            let id = move.values.id
            let (result, row) = apply(.move, id, move, moves[id])
            results.append(result)
            if let row {
                moves[id] = row
            }
        }
        for workout in body.workouts {
            let id = workout.id
            if var session = workout.session {
                if var old = sessions[id]?.values {
                    old.deleted = session.values.deleted
                    old.feel = session.values.feel
                    old.notes = session.values.notes
                    old.quiet = session.values.quiet
                    session.values = old
                }
                let (result, row) = apply(.session, id, session, sessions[id])
                results.append(result)
                if let row {
                    sessions[id] = row
                }
            }
            for var set in workout.sets {
                let key = set.values.id
                let slug = set.values.exercise
                let own = slug.hasPrefix("custom-") && moves[String(slug.dropFirst(7))] != nil
                if sessions[id] == nil || (!own && Lifts.catalogue[slug] == nil) {
                    results.append(SyncResult(
                        kind: .set, id: key, status: .rejected, reason: sessions[id] == nil ? "no_session" : "unknown_exercise"
                    ))
                    continue
                }
                if sets.contains(where: { $0.key != id && $0.value[key] != nil }) {
                    results.append(SyncResult(kind: .set, id: key, status: .rejected, reason: "id_taken"))
                    continue
                }
                set.values.setNumber = nil
                if let old = sets[id]?[key]?.values {
                    set.values.exercise = old.exercise
                    set.values.seq = old.seq
                    set.values.block = old.block
                    set.values.doneAt = old.doneAt
                    set.values.localDay = old.localDay
                }
                let (result, row) = apply(.set, key, set, sets[id]?[key])
                results.append(result)
                if let row {
                    sets[id, default: [:]][key] = row
                }
            }
        }
        if loseReply {
            loseReply = false
            throw Failure.lostReply
        }
        return try roundTrip(SyncPushResult(results: results))
    }

    private func apply<T>(
        _ kind: SyncResult.Kind, _ id: String, _ offer: SyncRow<T>, _ old: SyncRow<T>?
    ) -> (SyncResult, SyncRow<T>?) {
        if alwaysConflict || (old != nil && old?.rev != offer.baseRev && old?.values != offer.values) {
            return (SyncResult(kind: kind, id: id, status: .conflict), nil)
        }
        if let old, old.values == offer.values {
            return (SyncResult(kind: kind, id: id, status: .ok, rev: old.rev), nil)
        }
        revision += 1
        return (SyncResult(kind: kind, id: id, status: .ok, rev: revision), SyncRow(offer.values, rev: revision))
    }

    private func roundTrip<T: Codable>(_ value: T) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
    }
}

struct Phone: Sendable {
    let store: Store
    let engine: SyncEngine

    init(_ server: SyncServer, bind: Bool = true) async throws {
        store = try await Lifts.store()
        engine = SyncEngine(store: store, transport: server)
        if bind {
            try await store.bindAccount(id: "sam")
        }
    }

    @discardableResult
    func sync() async throws -> SyncReport {
        try await engine.sync(now: Fixed.now, zone: Fixed.melbourne)
    }

    func workout(_ exercise: String = Lifts.bench, kg: Double = 60, count: Int = 1) throws -> OpenWorkout {
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        let sets = (1...count).map { seq in
            DraftSet(
                id: store.newId(now: now), weightKg: kg, reps: 5, doneSeq: seq,
                doneDay: LocalDay(now, in: zone), doneAt: now.epochMilliseconds + Int64(seq) * 1000
            )
        }
        return OpenWorkout(
            id: store.newId(now: now), startedAt: now, timeZone: zone.identifier, planId: "local-plan", planName: "Push",
            blocks: [WorkoutBlock(id: "b", exercise: exercise, sets: sets)], nextSeq: count + 1
        )
    }

    func fix(_ set: String, kg: Double) async throws {
        try await store.fixSet(id: set, fact: SetFact(weightKg: kg, reps: 5), entered: nil, now: Fixed.now)
    }
}
