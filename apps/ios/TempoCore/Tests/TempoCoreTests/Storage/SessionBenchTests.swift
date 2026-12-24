import Foundation
import GRDB
import Testing
@testable import TempoCore

private let isRelease: Bool = {
    #if DEBUG
    false
    #else
    true
    #endif
}()

@Suite("Speed: sessions", .enabled(if: isRelease), .serialized)
struct SessionBenchTests {
    /// 800 finished sessions of 25 sets on disk, over 40 moves, beside a year of five meals and a weigh-in a day.
    private static func bigStore(_ folder: URL) async throws -> Store {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let pool = try DatabasePool(path: folder.appendingPathComponent("bench.sqlite").path)
        let store = try await Lifts.store(try AppDatabase(pool))
        let slugs = Lifts.catalogue.moves.prefix(40).map(\.slug)
        let first = try Lifts.day(1, month: 1).epochMilliseconds - 800 * 86_400_000
        try await store.write(now: Fixed.now) { write in
            var random = SplitMix(state: 3)
            for n in 0..<800 {
                let start = first + Int64(n) * 86_400_000
                let day = LocalDay(Date(timeIntervalSince1970: Double(start) / 1000), in: .gmt).description
                try write.put(SessionRecord(
                    id: "s\(n)", startedAt: start, endedAt: start + 3_600_000, timeZone: "UTC", localDay: day,
                    localHour: 18, quiet: n % 20 == 0, source: "live"
                ))
                for k in 0..<25 {
                    try write.put(SetRecord(
                        id: "s\(n)-\(k)", sessionId: "s\(n)", exercise: slugs[(n + k / 5 * 7) % slugs.count],
                        block: k / 5, seq: k + 1, doneAt: start, localDay: day,
                        weightKg: Double(random.below(60)) * 2.5, reps: 1 + random.below(14), rpe: 8
                    ))
                }
            }
        }
        let lastDay = try Lifts.day(28).epochMilliseconds
        try await store.write(now: Fixed.now) { write in
            let items = (0..<4).map { MealItem(name: "Something on the plate \($0)", kcal: 120 + $0 * 40) }
            for back in 0..<365 {
                let at = lastDay - Int64(back) * 86_400_000
                let day = LocalDay(Date(timeIntervalSince1970: Double(at) / 1000), in: .gmt).description
                for n in 0..<5 {
                    try write.put(MealRow(
                        id: "m\(back)-\(n)", occurredAt: at + Int64(n) * 3_600_000, timeZone: "UTC", localDay: day,
                        title: "Meal \(back * 5 % 37) \(n)", kcal: 720, estimateKcal: 700, items: items, questions: [], answers: [],
                        source: .typed, clientRequestId: "r\(back)-\(n)", hasPhoto: false
                    ))
                }
                try write.put(WeighInRow(
                    id: "w\(back)", measuredAt: at, timeZone: "UTC", localDay: day, weightKg: 80 - Double(back % 30) / 10, source: "typed"
                ))
            }
        }
        try await store.rebuildCache()
        return store
    }

    private static func median(rounds: Int = 9, _ body: (Int) async throws -> Void) async rethrows -> Double {
        var samples: [Double] = []
        let clock = ContinuousClock()
        for round in -2..<rounds {
            let start = clock.now
            try await body(round + 2)
            let elapsed = (clock.now - start).components
            if round >= 0 {
                samples.append(Double(elapsed.attoseconds) / 1e15 + Double(elapsed.seconds) * 1000)
            }
        }
        samples.sort()
        return samples[samples.count / 2]
    }

    @Test("800 sessions, 20,000 sets and a year of food stay inside the budgets")
    func budgets() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tempo-bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try await Self.bigStore(folder)
        #expect(try await Fixed.count(store, "set") == 20_000)
        #expect(try await Fixed.count(store, "meal") == 1_825)
        let food = try await Lifts.snapshot(store).food
        #expect(food.dayTotals.count == 60 && food.weighIns.count == 365)
        let slugs = Lifts.catalogue.moves.prefix(6).map(\.slug)
        let start = try Lifts.day(20)
        let sets = (0..<5).map { _ in Lifts.Set(80, 5, rpe: 7) }

        let snapshot = try await Self.median { _ in _ = try await Lifts.snapshot(store) }
        let facts = try await Self.median { _ in _ = try await store.facts(for: slugs, day: LocalDay(number: 0)) }
        // A new session each round, so all 30 rows are written; then the same one again, as after one tick.
        var workout = try Lifts.workout("live", at: start, slugs.map { ($0, sets) })
        let save = try await Self.median { round in
            if round > 0 {
                try await store.leaveOpen(id: "live\(round - 1)", now: start)
            }
            try await store.saveOpen(try Lifts.workout("live\(round)", at: start, slugs.map { ($0, sets) }), now: start)
        }
        try await store.leaveOpen(id: "live10", now: start)
        try await store.saveOpen(workout, now: start)
        let tick = try await Self.median { round in
            workout.blocks[0].sets[0].reps = 6 + round
            try await store.saveOpen(workout, now: start)
        }
        try await store.leaveOpen(id: "live", now: start)
        let finish = try await Self.median { round in
            try await Lifts.finish(store, try Lifts.workout("f\(round)", at: start, slugs.map { ($0, sets) }))
        }
        let rebuild = try await Self.median(rounds: 7) { _ in try await store.rebuildCache() }

        print("bench ms: snapshot \(snapshot), facts \(facts), saveOpen 30 new \(save), saveOpen one change \(tick), "
            + "finishOpen \(finish), rebuildCache \(rebuild)")
        #expect(snapshot < 30)
        #expect(facts < 5)
        #expect(save < 10)
        #expect(tick < 10)
        #expect(finish < 150)
        #expect(rebuild < 600)
    }
}
