import Foundation
import Testing
@testable import TempoCore

@Suite("Store: Android import")
struct ImportTests {
    private static let backup = Data("""
        {"v":3,"current":"p1","custom":[{"id":"c9","name":"Sled","muscle":"Legs","equip":"Machine","base":40,"reps":8}],
         "profiles":[{"id":"other","history":[{"date":"2026-01-01","sets":9}]},
          {"id":"p1","name":"A","history":[
           {"date":"2025-12-01","ex":["squat"],"sets":12,"volume":3000,"hour":7,"goal":2,"mins":40},
           {"date":"2026-02-03","ex":["bench","plank","c9","mystery"],"sets":5,"hour":19,"goal":4,"mins":50,"feel":"Easy",
            "lifts":{"mystery":[{"w":10,"r":8}],"c9":[{"w":40,"r":8}],"plank":[{"w":0,"r":60}],
                     "bench":[{"w":60,"r":5,"rpe":8},{"w":60,"r":4}]}}]}]}
        """.utf8)

    @Test("History comes in once, with slugs, holds, custom moves and legacy totals")
    func state() async throws {
        let store = try await Lifts.store()
        let now = try Fixed.now
        let zone = try Fixed.melbourne
        #expect(try await store.importAndroid(Self.backup, now: now, zone: zone) == 2)
        #expect(try await store.importAndroid(Self.backup, now: now, zone: zone) == 0)
        let app = try await Lifts.snapshot(store)
        #expect(app.sessions.count == 2)
        let old = app.sessions[0]
        #expect(old.sets == 12 && old.volumeKg == 3000 && old.exercises.isEmpty && old.minutes == 40 && old.localHour == 7)
        let new = app.sessions[1]
        #expect(new.localDay == LocalDay("2026-02-03") && new.localHour == 19 && new.feel == "Easy" && new.sets == 5)
        #expect(new.exercises.prefix(2) == [Lifts.bench, Lifts.plank])
        #expect(new.volumeKg == 60 * 9 + 320 + 80 && new.reps == 25)
        #expect(app.customMoves.map(\.name).sorted() == ["Sled", "mystery"])
        #expect(app.customMoves.allSatisfy { $0.baseKg > 0 && new.exercises.contains($0.slug) })
        #expect(app.lifts[Lifts.plank]?.record.longestHoldSeconds == 60)
        #expect(app.weekGoal == 4 && old.weekGoalThen == 2 && new.weekGoalThen == 4)
        let sets = try await store.session(id: new.id)
        #expect(sets.map(\.exercise).prefix(3) == [Lifts.bench, Lifts.bench, Lifts.plank])
        #expect(try await Fixed.count(store, "session") == 2)
        try await Lifts.matchesRebuild(store)

        // A removed session does not come back.
        try await store.deleteSession(id: new.id, now: now)
        #expect(try await store.importAndroid(Self.backup, now: now, zone: zone) == 0)
    }

    @Test("One profile's export imports too, and other JSON is refused")
    func profile() async throws {
        let store = try await Lifts.store()
        let zone = try Fixed.melbourne
        let file = Data(#"{"id":"p2","history":[{"date":"2026-02-03","lifts":{"pushup":[{"w":0,"r":12}]}}]}"#.utf8)
        #expect(try await store.importAndroid(file, now: Fixed.now, zone: zone) == 1)
        #expect(try await Lifts.snapshot(store).lifts[Lifts.pushups]?.record.mostReps == 12)
        for bad in ["{}", "nonsense", #"{"profiles":[]}"#] {
            await #expect(throws: StoreError.corrupt("Android backup")) {
                try await store.importAndroid(Data(bad.utf8), now: Fixed.now, zone: zone)
            }
        }
    }

    @Test("A set with nothing done in it is left out")
    func empty() async throws {
        let store = try await Lifts.store()
        let file = Data(#"{"id":"p4","history":[{"date":"2026-02-03","lifts":{"bench":[{"w":60,"r":0},{"w":60,"r":5}]}}]}"#.utf8)
        #expect(try await store.importAndroid(file, now: Fixed.now, zone: Fixed.melbourne) == 1)
        let session = try #require(try await Lifts.snapshot(store).sessions.first)
        #expect(try await store.session(id: session.id).map(\.fact.reps) == [5])
        try await Lifts.matchesRebuild(store)
    }

    @Test("A damaged file never crashes the app or brings in someone else's training")
    func damaged() async throws {
        let store = try await Lifts.store()
        let zone = try Fixed.melbourne
        let huge = Data(#"{"id":"p3","history":[{"date":"2026-02-03","mins":9000000000000000000,"lifts":{"bench":[{"w":1e300,"r":9000000000000000000},{"w":1e300,"r":9000000000000000000}]}},{"date":"2026-02-04","sets":9000000000000000000,"volume":1e300},{"date":"2026-+2-05","sets":3}]}"#.utf8)
        #expect(try await store.importAndroid(huge, now: Fixed.now, zone: zone) == 2)
        let app = try await Lifts.snapshot(store)
        #expect(app.sessions.map(\.minutes) == [1440, 1])
        #expect(app.sessions.allSatisfy { $0.volumeKg.isFinite })

        let people = #"[{"id":"a","history":[]},{"id":"b","history":[]}]"#
        for file in [
            #"{"current":"gone","profiles":\#(people)}"#, #"{"profiles":\#(people)}"#,
            #"{"profiles":[{"history":[]},{"id":"b","history":[]}]}"#,
        ] {
            let twoPeople = Data(file.utf8)
            await #expect(throws: StoreError.corrupt("Android backup")) {
                try await store.importAndroid(twoPeople, now: Fixed.now, zone: zone)
            }
        }
    }
}
