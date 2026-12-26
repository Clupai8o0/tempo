import Foundation
import Testing
@testable import TempoCore

struct WorkoutHoldTests {
    let facts = Lab.facts()

    @Test func plankHoldStoppedEarlyLogsAtLeastOneSecond() {
        for (after, seconds) in [(1.3, 1), (0.2, 1), (12.9, 12), (99, 45)] {
            var w = Lab.start([Lab.line("plank", 1)])
            w.startHold(Lab.at(0, 0), now: Lab.now)
            w.stopHold(facts: facts, today: Lab.today, now: Lab.now.addingTimeInterval(after))
            #expect(w.blocks[0].sets[0].isDone)
            #expect(w.blocks[0].sets[0].reps == seconds)
            #expect(w.hold == nil)
        }
    }

    @Test func holdCountdownCompletesAtTargetWithoutATimer() {
        var w = Lab.start([Lab.line("plank", 1)])
        w.startHold(Lab.at(0, 0), now: Lab.now)
        #expect(w.hold?.targetSeconds == 45)
        #expect(w.finishHoldIfDue(facts: facts, today: Lab.today, now: Lab.now.addingTimeInterval(1)) == nil)
        #expect(w.holdSecondsLeft(now: Lab.now.addingTimeInterval(1)) == 44)
        let result = w.finishHoldIfDue(facts: facts, today: Lab.today, now: Lab.now.addingTimeInterval(600))
        #expect(result != nil)
        #expect(w.blocks[0].sets[0].reps == 45)
        #expect(w.blocks[0].sets[0].doneAt == 1_800_000_045_000)
        #expect(w.hold == nil)
        #expect(w.holdSecondsLeft(now: Lab.now) == nil)
    }

    @Test func cancelAndTickClearTheHold() {
        var w = Lab.start([Lab.line("plank", 2)])
        w.startHold(Lab.at(0, 0), now: Lab.now)
        w.cancelHold()
        #expect(w.hold == nil && !w.blocks[0].sets[0].isDone)
        #expect(w.stopHold(facts: facts, today: Lab.today, now: Lab.now) == TickResult())
        w.startHold(Lab.at(0, 0), now: Lab.now)
        w.tickLab(0, 0)
        #expect(w.hold == nil)
    }

    @Test func stoppingEarlyKeepsTheLaterTargets() {
        var w = Lab.start([Lab.line("plank", 3)])
        w.setReps(Lab.at(0, 0), 60, facts: facts)
        w.startHold(Lab.at(0, 0), now: Lab.now)
        w.stopHold(facts: facts, today: Lab.today, now: Lab.now.addingTimeInterval(20))
        #expect(w.blocks[0].sets.map(\.reps) == [20, 60, 60])
        #expect(w.blocks[0].sets[0].edited)
    }

    @Test func steppersLeaveARunningHoldAlone() {
        var w = Lab.start([Lab.line("plank", 1)])
        w.startHold(Lab.at(0, 0), now: Lab.now)
        let before = w
        w.adjustReps(Lab.at(0, 0), by: 1, facts: facts)
        w.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
        w.setReps(Lab.at(0, 0), 90, facts: facts)
        w.setWeight(Lab.at(0, 0), typed: 20, unit: .kg)
        #expect(w == before)
    }

    @Test func quickEntryCompletesARunningHold() {
        var w = Lab.start([Lab.line("plank", 2)])
        w.startHold(Lab.at(0, 0), now: Lab.now)
        let result = w.logLab(0, [SetFact(weightKg: 0, reps: 50)])
        #expect(w.hold == nil)
        #expect(w.blocks[0].sets[0].isDone)
        #expect(w.blocks[0].sets[1].reps == 50)
        #expect(result.restSeconds == 45)
    }

    @Test func openingAnEarlierSetAgainLeavesTheRunningHoldAlone() {
        var w = Lab.start([Lab.line("plank", 3)])
        w.tickLab(0, 0)
        w.startHold(Lab.at(0, 1), now: Lab.now)
        w.untick(Lab.at(0, 0), facts: facts)
        #expect(!w.blocks[0].sets[0].isDone)
        #expect(w.hold?.set == 1)
    }

    @Test func aSecondHoldLeavesTheRunningOneAlone() {
        var w = Lab.start([Lab.line("plank", 2)])
        w.startHold(Lab.at(0, 0), now: Lab.now)
        let running = w.hold
        w.startHold(Lab.at(0, 1), now: Lab.now.addingTimeInterval(10))
        #expect(w.hold == running)
    }
}
