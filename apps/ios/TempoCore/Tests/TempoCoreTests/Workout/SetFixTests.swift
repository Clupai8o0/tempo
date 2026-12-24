import Testing
@testable import TempoCore

@Suite("Fixing a past set")
struct SetFixTests {
    private func session(_ id: String, quiet: Bool = false, _ sets: [(Double, Int)]) -> LiftSession {
        LiftSession(id: id, localDay: LocalDay(number: 1), quiet: quiet, sets: sets.enumerated().map { index, set in
            LoggedSet(id: "\(id)\(index)", sessionId: id, exercise: "x", block: 0, fact: SetFact(weightKg: set.0, reps: set.1))
        })
    }

    @Test("A typo that was the best gives the best back")
    func typo() {
        let sessions = [session("a", [(80, 5), (80, 6)]), session("b", [(82.5, 5), (92.5, 5)]), session("q", quiet: true, [(200, 1)])]
        #expect(SetFix.effect(of: "b1", to: SetFact(weightKg: 82.5, reps: 4), in: sessions, assisted: false) == .fallsBack(to: SetFact(weightKg: 82.5, reps: 5)))
        #expect(SetFix.effect(of: "b1", to: SetFact(weightKg: 90, reps: 5), in: sessions, assisted: false) == .becomesBest(SetFact(weightKg: 90, reps: 5)))
        #expect(SetFix.effect(of: "b1", to: SetFact(weightKg: 92.5, reps: 5), in: sessions, assisted: false) == .none)
        #expect(SetFix.effect(of: "b1", to: nil, in: sessions, assisted: false) == .fallsBack(to: SetFact(weightKg: 82.5, reps: 5)))
        #expect(SetFix.effect(of: "a0", to: SetFact(weightKg: 100, reps: 1), in: sessions, assisted: false) == .becomesBest(SetFact(weightKg: 100, reps: 1)))
        #expect(SetFix.effect(of: "a0", to: SetFact(weightKg: 60, reps: 5), in: sessions, assisted: false) == .none)
        #expect(SetFix.effect(of: "q0", to: SetFact(weightKg: 300, reps: 1), in: sessions, assisted: false) == .none)
    }

    @Test("A tie keeps the best, the only set clears it, and less help is better")
    func edges() {
        #expect(SetFix.effect(of: "a1", to: nil, in: [session("a", [(80, 5), (80, 5)])], assisted: false) == .none)
        #expect(SetFix.effect(of: "a0", to: nil, in: [session("a", [(80, 5)])], assisted: false) == .clearsBest)
        let help = [session("a", [(30, 5), (20, 5)])]
        #expect(SetFix.effect(of: "a1", to: SetFact(weightKg: 40, reps: 5), in: help, assisted: true) == .fallsBack(to: SetFact(weightKg: 30, reps: 5)))
        #expect(SetFix.effect(of: "a0", to: SetFact(weightKg: 10, reps: 5), in: help, assisted: true) == .becomesBest(SetFact(weightKg: 10, reps: 5)))
    }
}
