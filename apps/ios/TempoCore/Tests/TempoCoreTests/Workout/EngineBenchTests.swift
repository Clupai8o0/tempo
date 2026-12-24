import Foundation
import Testing
@testable import TempoCore

@Suite("Workout speed")
struct WorkoutBenchTests {
    @Test("A tick in a 60-set session stays under 0.2 ms in release")
    func tickSixtySets() {
        let history = (0..<200).map { SetFact(weightKg: 20 + Double($0 % 40) * 2.5, reps: 1 + $0 % 12) }
        let facts = Lab.facts(history: ["squat": history])
        var w = Lab.workout(Array(repeating: Lab.set(100, edited: true), count: 60))
        for i in 0..<59 {
            w.tickLab(0, i, facts)
        }
        let ms = Bench.median(rounds: 100) {
            var copy = w
            copy.tickLab(0, 59, facts)
        }
        #if DEBUG
        // Unoptimised builds are several times slower; this only catches a blow-up.
        #expect(ms < 2, "median \(ms) ms")
        #else
        #expect(ms < 0.2, "median \(ms) ms")
        #endif
    }
}
