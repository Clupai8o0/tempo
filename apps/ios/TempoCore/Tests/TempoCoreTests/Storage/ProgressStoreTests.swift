import Foundation
import Testing
@testable import TempoCore

private typealias S = Lifts.Set

@Suite("Store: progress")
struct ProgressStoreTests {
    @Test("A lift's rise is its last top set less its first, inside twelve weeks")
    func trends() async throws {
        let store = try await Lifts.store()
        // 28 March 2026 is a Saturday, so the window opens on Monday 5 January.
        for (id, day, month, quiet, kg) in [
            ("old", 4, 1, false, 40.0), ("a", 5, 1, false, 60.0), ("b", 10, 2, false, 70.0), ("easy", 20, 2, true, 30.0), ("c", 9, 3, false, 65.0),
        ] {
            try await Lifts.finish(store, Lifts.workout(id, at: Lifts.day(day, month: month), quiet: quiet, [
                (Lifts.bench, [S(kg - 5, 8), S(kg, 5)]), (Lifts.squat, [S(100, 5)]), (Lifts.pushups, [S(0, 10)]),
            ]))
        }
        let progress = try await Lifts.snapshot(store).progress
        #expect(progress.trends == [
            LiftTrend(exercise: Lifts.bench, firstDay: LocalDay("2026-01-05")!, firstKg: 60, lastDay: LocalDay("2026-03-09")!, lastKg: 65),
        ])
        #expect(progress.sets == [Lifts.bench: 2, Lifts.squat: 1, Lifts.pushups: 1])
    }

    @Test("Deleted sessions leave the rise and the counts")
    func deleted() async throws {
        let store = try await Lifts.store()
        for (id, day, kg) in [("a", 2, 60.0), ("b", 9, 65.0), ("c", 16, 70.0)] {
            try await Lifts.finish(store, Lifts.workout(id, at: Lifts.day(day), [(Lifts.bench, [S(kg, 5)])]))
        }
        try await store.deleteSession(id: "c", now: Fixed.now)
        let progress = try await Lifts.snapshot(store).progress
        #expect(progress.trends.map(\.gainKg) == [5])
        #expect(progress.sets == [Lifts.bench: 2])
    }

    @Test("The biggest jump compares a week with the session before it")
    func biggestJump() async throws {
        let store = try await Lifts.store()
        try await Lifts.finish(store, Lifts.workout("a", at: Lifts.day(2), [(Lifts.bench, [S(60, 5)]), (Lifts.squat, [S(100, 5)])]))
        try await Lifts.finish(store, Lifts.workout("b", at: Lifts.day(9), [(Lifts.bench, [S(62.5, 5)]), (Lifts.squat, [S(110, 5)])]))
        try await Lifts.finish(store, Lifts.workout("c", at: Lifts.day(11), [(Lifts.squat, [S(105, 5)])]))
        let first = try await store.biggestJump(week: LocalDay("2026-03-02")!)
        #expect(first == nil)
        let second = try #require(try await store.biggestJump(week: LocalDay("2026-03-09")!))
        #expect(second.exercise == Lifts.squat && second.gainKg == 10)
    }
}
