import Foundation
import GRDB
import Testing
@testable import TempoCore

private typealias S = Lifts.Set

@Suite("Store: sessions and the cache")
struct SessionStoreTests {
    @Test("Saving keeps ticked sets and the draft; unticking removes the row")
    func saveOpen() async throws {
        let store = try await Lifts.store()
        let start = try Lifts.day(9)
        var workout = try Lifts.workout("a", at: start, [
            (Lifts.bench, [S(60, 5, rpe: 8), S(60, 5, done: false)]), (Lifts.plank, [S(0, 45)]),
        ])
        try await store.saveOpen(workout, now: start)
        #expect(try await Lifts.snapshot(store).open == workout)
        #expect(try await Fixed.count(store, "set") == 2)
        let hold = try await store.read { try SetRecord.fetchOne($0, key: "a-1-0") }
        #expect(hold?.holdSeconds == 45 && hold?.reps == nil)
        #expect(try await Lifts.snapshot(store).sessions.isEmpty)
        #expect(try await Lifts.cache(store).isEmpty)

        workout.blocks[0].sets[0].doneSeq = nil
        workout.blocks[0].sets[1].doneSeq = 3
        workout.blocks[0].sets[1].weightKg = 62.5
        try await store.saveOpen(workout, now: start)
        #expect(try await store.session(id: "a").map(\.id) == ["a-1-0", "a-0-1"])
        #expect(try await Fixed.count(store, "set") == 2)
        #expect(try await Fixed.count(store, "session") == 1)
    }

    @Test("An unreadable draft is remade from the set rows")
    func lostDraft() async throws {
        let store = try await Lifts.store()
        let start = try Lifts.day(9)
        let workout = try Lifts.workout("a", at: start, [
            (Lifts.bench, [S(60, 5), S(62.5, 3, rpe: 9)]), (Lifts.plank, [S(0, 30)]),
        ])
        try await store.saveOpen(workout, now: start)
        try await store.write(now: start) { try $0.db.execute(sql: "UPDATE session_draft SET json = x'00'") }
        let open = try #require(try await Lifts.snapshot(store).open)
        #expect(open.id == "a" && open.startedAt == start && open.nextSeq == 4)
        #expect(open.blocks.map(\.exercise) == [Lifts.bench, Lifts.plank])
        #expect(open.blocks.flatMap(\.sets).map(\.fact) == workout.blocks.flatMap(\.sets).map(\.fact))
        #expect(open.blocks.flatMap(\.sets).map(\.doneSeq) == [1, 2, 3])
    }

    @Test("Finishing fills the lists, records, milestones and facts")
    func finish() async throws {
        let store = try await Lifts.store()
        try await store.savePlan(Plan(id: "p", name: "Push", items: []), now: Fixed.now)
        let first = try Lifts.workout("a", at: Lifts.day(2), planId: "p", [
            (Lifts.bench, [S(60, 5), S(60, 5), S(60, 5, done: false)]), (Lifts.plank, [S(0, 45)]),
        ])
        try await Lifts.finish(store, first)
        let second = try Lifts.workout("b", at: Lifts.day(4), [(Lifts.bench, [S(65, 5), S(65, 6)])])
        try await Lifts.finish(store, second)
        try await store.deletePlan(id: "p", now: Fixed.now)

        let app = try await Lifts.snapshot(store)
        #expect(app.open == nil)
        #expect(app.sessions.map(\.id) == ["a", "b"])
        let row = app.sessions[0]
        #expect(row.localDay == LocalDay("2026-03-02") && row.localHour == 18 && row.minutes == 30)
        #expect(row.exercises == [Lifts.bench, Lifts.plank])
        #expect(row.sets == 3 && row.reps == 10 && row.volumeKg == 600 && row.records == 0)
        #expect(row.planName == "Push" && row.planId == "p" && row.weekGoalThen == 3)
        let bench = try #require(app.lifts[Lifts.bench])
        #expect(bench.sessions == 2 && bench.lastDay == LocalDay("2026-03-04") && bench.record.heaviestKg == 65)
        #expect(bench.lastSets == [SetFact(weightKg: 65, reps: 5), SetFact(weightKg: 65, reps: 6)])
        #expect(app.milestones == [.first: LocalDay("2026-03-02")!, .firstpr: LocalDay("2026-03-04")!])
        #expect(try await store.session(id: "b").first?.records == [.weight])
        #expect(try await store.lift(slug: Lifts.bench).map(\.id) == ["a", "b"])
        #expect(try await Fixed.count(store, "session_draft") == 0)
        #expect(try await Fixed.count(store, "set") == 5)

        let facts = try await store.facts(for: [Lifts.bench, Lifts.squat, "nope"], day: LocalDay("2026-03-05")!)
        #expect(facts.keys.sorted() == [Lifts.bench, Lifts.squat])
        #expect(facts[Lifts.bench]?.bestKg == 65 && facts[Lifts.bench]?.record == bench.record)
        #expect(facts[Lifts.squat]?.record == LiftRecord() && facts[Lifts.squat]?.bestKg == nil)
        await #expect(throws: StoreError.notFound) {
            try await store.saveOpen(second, now: Fixed.now)
        }
        try await Lifts.matchesRebuild(store)
    }

    @Test("Nothing ticked cannot finish, and leaving removes every trace")
    func leave() async throws {
        let store = try await Lifts.store()
        let start = try Lifts.day(9)
        var workout = try Lifts.workout("a", at: start, [(Lifts.bench, [S(60, 5)])])
        try await store.saveOpen(workout, now: start)
        workout.blocks[0].sets[0].doneSeq = nil
        let empty = workout
        await #expect(throws: StoreError.nothingLogged) {
            try await store.finishOpen(empty, at: start)
        }
        #expect(try await Fixed.count(store, "set") == 1)
        try await store.leaveOpen(id: "a", now: start)
        for table in ["session", "set", "session_draft"] {
            #expect(try await Fixed.count(store, table) == 0)
        }
    }

    @Test("A second open session finishes the first if it has sets, else removes it")
    func stray() async throws {
        let store = try await Lifts.store()
        let a = try Lifts.workout("a", at: Lifts.day(2), [(Lifts.bench, [S(60, 5)])])
        let b = try Lifts.workout("b", at: Lifts.day(3), [(Lifts.bench, [S(60, 5, done: false)])])
        let c = try Lifts.workout("c", at: Lifts.day(4), [(Lifts.bench, [S(60, 5)])])
        for workout in [a, b, c] {
            try await store.saveOpen(workout, now: workout.startedAt)
        }
        let app = try await Lifts.snapshot(store)
        #expect(app.sessions.map(\.id) == ["a"] && app.open?.id == "c")
        #expect(try await Fixed.count(store, "session") == 2)
        try await Lifts.matchesRebuild(store)
    }

    @Test("The bump follows ratings, feel, quiet days and weight steps")
    func bumps() async throws {
        let store = try await Lifts.store()
        let day = LocalDay("2026-03-20")!
        func bump(_ slug: String) async throws -> (Double?, String?) {
            let facts = try await store.facts(for: [slug], day: day)[slug]
            return (facts?.bumpKg, facts?.bumpWhy)
        }
        try await Lifts.finish(store, try Lifts.workout("a", at: Lifts.day(2), [
            (Lifts.bench, [S(60, 5, rpe: 7)]), (Lifts.squat, [S(100, 5, rpe: 9)]),
        ]))
        #expect(try await bump(Lifts.bench) == (2.5, "rpe"))
        #expect(try await bump(Lifts.squat) == (nil, nil))
        try await store.setFeel(session: "a", feel: "Easy", now: Fixed.now)
        #expect(try await bump(Lifts.squat) == (2.5, "easy"))
        #expect(try await Lifts.snapshot(store).sessions[0].feel == "Easy")
        try await store.setMovePref(MovePref(weightStepKg: 1), exercise: Lifts.bench, now: Fixed.now)
        #expect(try await bump(Lifts.bench) == (1, "rpe"))
        // A later session with only the bench leaves the squat's bump alone.
        try await Lifts.finish(store, try Lifts.workout("b", at: Lifts.day(4), quiet: true, [
            (Lifts.bench, [S(50, 5, rpe: 6)]),
        ]))
        #expect(try await bump(Lifts.bench) == (nil, nil))
        #expect(try await bump(Lifts.squat) == (2.5, "easy"))
        let lift = try await Lifts.snapshot(store).lifts[Lifts.bench]
        #expect(lift?.lastDay == LocalDay("2026-03-04") && lift?.lastSets.first?.weightKg == 60 && lift?.record.count == 1)
        try await Lifts.matchesRebuild(store)
    }

    @Test("Fixing and deleting the past changes records, totals and milestones")
    func editPast() async throws {
        let store = try await Lifts.store()
        try await Lifts.finish(store, try Lifts.workout("a", at: Lifts.day(2), [(Lifts.bench, [S(60, 5)]), (Lifts.plank, [S(0, 20)])]))
        try await Lifts.finish(store, try Lifts.workout("b", at: Lifts.day(4), [
            (Lifts.bench, [S(70, 5), S(70, 5)]), (Lifts.plank, [S(0, 30)]),
        ]))
        try await store.fixSet(
            id: "b-0-0", fact: SetFact(weightKg: 55, reps: 5, rpe: 8), entered: EnteredWeight(value: 55, unit: .kg),
            now: Fixed.now
        )
        try await store.fixSet(id: "b-1-0", fact: SetFact(weightKg: 0, reps: 40), entered: nil, now: Fixed.now)
        var sets = try await store.session(id: "b")
        #expect(sets[0].fact == SetFact(weightKg: 55, reps: 5, rpe: 8) && sets[0].entered?.value == 55)
        #expect(sets[2].fact.reps == 40 && sets[2].records == [.hold])
        #expect(try await store.read { try SetRecord.fetchOne($0, key: "b-1-0") }?.holdSeconds == 40)
        try await Lifts.matchesRebuild(store)

        try await store.deleteSet(id: "b-0-1", now: Fixed.now)
        try await store.deleteSet(id: "b-0-0", now: Fixed.now)
        #expect(try await Lifts.snapshot(store).milestones[.firstpr] == LocalDay("2026-03-04"))
        try await store.deleteSet(id: "b-1-0", now: Fixed.now)
        var app = try await Lifts.snapshot(store)
        #expect(app.sessions.map(\.id) == ["a"] && app.milestones[.firstpr] == nil && app.lifts[Lifts.plank]?.sessions == 1)
        sets = try await store.session(id: "b")
        #expect(sets.isEmpty)
        try await Lifts.matchesRebuild(store)

        try await store.deleteSession(id: "a", now: Fixed.now)
        app = try await Lifts.snapshot(store)
        #expect(app.sessions.isEmpty && app.lifts.isEmpty && app.milestones.isEmpty)
        #expect(try await Lifts.cache(store).isEmpty)
        await #expect(throws: StoreError.notFound) {
            try await store.deleteSession(id: "a", now: Fixed.now)
        }
    }

    @Test("A week's goal is the last one set in it, and changing it takes no milestone back")
    func goalChangedMidWeek() async throws {
        let store = try await Lifts.store()
        let zone = try Fixed.melbourne
        try await store.setWeekGoal(2, now: Lifts.day(1), zone: zone)
        try await Lifts.finish(store, try Lifts.workout("a", at: Lifts.day(2), [(Lifts.pushups, [S(0, 10)])]))
        try await Lifts.finish(store, try Lifts.workout("b", at: Lifts.day(3), [(Lifts.pushups, [S(0, 11)])]))
        #expect(try await Lifts.snapshot(store).milestones[.weekgoal] == LocalDay("2026-03-03"))
        try await store.setWeekGoal(4, now: Lifts.day(5), zone: zone)
        var app = try await Lifts.snapshot(store)
        #expect(app.sessions.map(\.weekGoalThen) == [4, 4])
        #expect(app.milestones[.weekgoal] == LocalDay("2026-03-03"))

        let other = try await Lifts.store()
        try await other.setWeekGoal(4, now: Lifts.day(1), zone: zone)
        try await Lifts.finish(other, try Lifts.workout("a", at: Lifts.day(2), [(Lifts.pushups, [S(0, 10)])]))
        try await Lifts.finish(other, try Lifts.workout("b", at: Lifts.day(3), [(Lifts.pushups, [S(0, 11)])]))
        #expect(try await Lifts.snapshot(other).milestones[.weekgoal] == nil)
        try await other.setWeekGoal(2, now: Lifts.day(5), zone: zone)
        app = try await Lifts.snapshot(other)
        #expect(app.sessions.map(\.weekGoalThen) == [2, 2])
        #expect(app.milestones[.weekgoal] == LocalDay("2026-03-03"))
    }

    @Test("A goal set after flying west still wins")
    func goalFlyingWest() async throws {
        let store = try await Lifts.store()
        let now = try Fixed.at(2026, 3, 10, 9, in: Fixed.melbourne)
        try await store.setWeekGoal(5, now: now, zone: Fixed.melbourne)
        let honolulu = try #require(TimeZone(identifier: "Pacific/Honolulu"))
        try await store.setWeekGoal(4, now: now.addingTimeInterval(3600), zone: honolulu)
        #expect(try await Lifts.snapshot(store).weekGoal == 4)
    }

    @Test("Each session keeps the goal of its week")
    func goals() async throws {
        let store = try await Lifts.store()
        let zone = try Fixed.melbourne
        try await Lifts.finish(store, try Lifts.workout("a", at: Lifts.day(2), [(Lifts.pushups, [S(0, 10)])]))
        try await store.setWeekGoal(1, now: Lifts.day(9), zone: zone)
        try await Lifts.finish(store, try Lifts.workout("b", at: Lifts.day(10), [(Lifts.pushups, [S(0, 11)])]))
        try await store.setWeekGoal(5, now: Lifts.day(16), zone: zone)
        let app = try await Lifts.snapshot(store)
        #expect(app.sessions.map(\.weekGoalThen) == [1, 1])
        try await Lifts.matchesRebuild(store)
    }

    @Test("The cache equals a rebuild after each of 200 random edits")
    func randomEdits() async throws {
        let store = try await Lifts.store()
        var random = SplitMix(state: 7)
        let moves = [Lifts.bench, Lifts.squat, Lifts.pushups, Lifts.plank, "band-assisted-pull-up", "gone"]
        var sessions: [String] = []
        for step in 0..<200 {
            let past = try await store.read { db in
                try String.fetchAll(db, sql: """
                    SELECT s.id FROM "set" s JOIN session w ON w.id = s.session_id
                    WHERE s.deleted_at IS NULL AND w.deleted_at IS NULL AND w.ended_at IS NOT NULL ORDER BY s.id
                    """)
            }
            let choice = past.isEmpty ? 0 : random.below(10)
            switch choice {
            case 0...3:
                let id = "r\(step)"
                let blocks = (0...random.below(2)).map { _ in
                    (moves[random.below(moves.count)], (0...random.below(2)).map { _ in
                        S(Double(random.below(8)) * 10, 1 + random.below(14), rpe: random.below(2) == 0 ? 7 : 9)
                    })
                }
                let start = try Lifts.day(1 + random.below(28), month: 1 + random.below(5))
                try await Lifts.finish(store, try Lifts.workout(id, at: start, quiet: random.below(5) == 0, blocks))
                sessions.append(id)
            case 4, 5:
                try await store.fixSet(
                    id: past[random.below(past.count)],
                    fact: SetFact(weightKg: Double(random.below(10)) * 10, reps: 1 + random.below(14)), entered: nil,
                    now: Fixed.now
                )
            case 6:
                try await store.deleteSet(id: past[random.below(past.count)], now: Fixed.now)
            case 7:
                let live = try await Lifts.snapshot(store).sessions.map(\.id)
                try await store.deleteSession(id: live[random.below(live.count)], now: Fixed.now)
            case 8:
                let live = try await Lifts.snapshot(store).sessions.map(\.id)
                let feel = ["Easy", "Good", "Hard"][random.below(3)]
                try await store.setFeel(session: live[random.below(live.count)], feel: feel, now: Fixed.now)
            default:
                let goal = 1 + random.below(4)
                try await store.setWeekGoal(goal, now: Lifts.day(1 + random.below(28)), zone: Fixed.melbourne)
            }
            try await Lifts.matchesRebuild(store, "step \(step), choice \(choice)")
        }
        #expect(sessions.count > 40)
    }

    @Test("A finished session keeps the name its plan had, and a ready-made one keeps its name")
    func planNames() async throws {
        let store = try await Lifts.store()
        try await store.savePlan(Plan(id: "p", name: "Push", items: []), now: Fixed.now)
        var planned = try Lifts.workout("a", at: Lifts.day(2), planId: "p", [(Lifts.pushups, [Lifts.Set(0, 10)])])
        planned.planName = "Push"
        try await store.finishOpen(planned, at: Lifts.day(2, hour: 19))
        var starter = try Lifts.workout("b", at: Lifts.day(3), [(Lifts.pushups, [Lifts.Set(0, 10)])])
        starter.planName = "Full body"
        try await store.finishOpen(starter, at: Lifts.day(3, hour: 19))
        try await store.savePlan(Plan(id: "p", name: "Chest day", items: []), now: Fixed.now)
        #expect(try await Lifts.snapshot(store).sessions.map(\.planName) == ["Push", "Full body"])
    }
}

/// A small seeded generator, so a failing run can be repeated.
struct SplitMix {
    var state: UInt64

    mutating func below(_ bound: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((z ^ (z >> 31)) % UInt64(bound))
    }
}
