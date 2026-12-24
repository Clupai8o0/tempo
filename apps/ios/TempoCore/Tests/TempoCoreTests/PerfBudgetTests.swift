import Foundation
import GRDB
import Testing
@testable import TempoCore

/// Micro-benchmark harness. Each benchmark runs a few warm-up rounds, then times `rounds`
/// runs and fails when the median goes over its budget. CI runs these with `swift test`
/// (scripts/test.sh) so a slowdown fails the build. Later phases add their own benchmarks
/// (save a set, rebuild bests, the 800-session big-history test) with `Bench.median`.
enum Bench {
    static func median(rounds: Int = 15, warmup: Int = 3, _ body: () throws -> Void) rethrows -> Double {
        for _ in 0..<warmup {
            try body()
        }
        var samples: [Double] = []
        samples.reserveCapacity(rounds)
        let clock = ContinuousClock()
        for _ in 0..<rounds {
            let elapsed = try clock.measure(body)
            samples.append(Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000)
        }
        samples.sort()
        return samples[samples.count / 2]
    }
}

@Suite("Speed budgets")
struct PerfBudgetTests {
    @Test("Budgets match docs/21")
    func budgets() {
        #expect(SpeedBudget.launchMs(maxFramesPerSecond: 120) == 400)
        #expect(SpeedBudget.launchMs(maxFramesPerSecond: 60) == 700)
        #expect(SpeedBudget.saveSetMs == 50)
    }

    @Test("Opening and migrating a database stays well under the save budget")
    func openDatabase() throws {
        let ms = try Bench.median {
            let db = try AppDatabase.inMemory()
            _ = try db.sqliteVersion()
        }
        #expect(ms < SpeedBudget.saveSetMs, "median \(ms) ms")
    }

    @Test("A one-row write in a transaction stays under the save budget")
    func singleWrite() throws {
        let db = try AppDatabase.inMemory()
        try db.writer.write { db in
            try db.execute(sql: "CREATE TABLE bench(id INTEGER PRIMARY KEY, kg REAL NOT NULL, reps INTEGER NOT NULL)")
        }
        let ms = try Bench.median(rounds: 50) {
            try db.writer.write { db in
                try db.execute(sql: "INSERT INTO bench(kg, reps) VALUES (?, ?)", arguments: [100.0, 5])
            }
        }
        #expect(ms < SpeedBudget.saveSetMs, "median \(ms) ms")
    }
}
