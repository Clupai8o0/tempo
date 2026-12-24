import Testing
@testable import TempoCore

@Suite("Replay speed")
struct ReplayBenchTests {
    @Test("Replaying 20,000 sets stays under 200 ms in release")
    func replayBigHistory() {
        let moves = Dictionary(uniqueKeysWithValues: (0..<20).map {
            ("move-\($0)", MoveTraits(slug: "move-\($0)", equipment: "Barbell", baseKg: 20, reps: 8))
        })
        // 800 sessions of 25 sets.
        let sessions = (0..<800).map { session in
            ReplaySession(
                id: "s\(session)", localDay: LocalDay(number: 18_000 + session * 2), startedAt: Int64(session),
                quiet: false,
                sets: (0..<25).map { index in
                    ReplaySet(
                        id: "s\(session)-\(index)", exercise: "move-\((session + index / 5) % 20)", seq: index,
                        fact: SetFact(weightKg: 20 + Double((session * 7 + index) % 60) * 2.5, reps: 1 + (session + index) % 12)
                    )
                }
            )
        }
        var sets = 0
        let ms = Bench.median(rounds: 5, warmup: 1) {
            sets = Replay.run(sessions: sessions, moves: moves).totals.sets
        }
        #expect(sets == 20_000)
        print("Replay of 20,000 sets: median \(ms) ms")
        #if !DEBUG
        #expect(ms < 200, "median \(ms) ms")
        #endif
    }
}
