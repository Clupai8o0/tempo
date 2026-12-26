import Foundation
import Testing
@testable import TempoCore

struct WorkoutEditTests {
    let facts = Lab.facts()

    @Test func stepperUsesOverrideWithoutLosingPrecision() {
        var facts = facts
        facts["squat"]?.weightStepKg = 1.25
        var w = Lab.workout([Lab.set(60), Lab.set(60), Lab.set(60)])
        w.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
        #expect(w.column(0, \.weightKg) == [61.25, 61.25, 61.25])
        #expect(w.column(0, \.edited) == [true, false, false])
        #expect(w.blocks[0].sets[0].entered == nil)
    }

    @Test func poundStepsMoveTheShownNumber() {
        var w = Lab.workout([Lab.set(0), Lab.set(0)])
        w.setWeight(Lab.at(0, 0), typed: 135, unit: .lb)
        #expect(w.blocks[0].sets[0].entered == EnteredWeight(value: 135, unit: .lb))
        w.adjustWeight(Lab.at(0, 0), by: 1, unit: .lb, facts: facts)
        #expect(w.column(0, \.entered) == Array(repeating: EnteredWeight(value: 140, unit: .lb), count: 2))
        #expect(w.blocks[0].sets[0].weightKg == WeightUnit.lb.toKg(140))
        #expect(WeightUnit.lb.step(fromKg: 2.5) == 5)
        #expect(WeightUnit.lb.step(fromKg: 1) == 2.5)
        #expect(WeightUnit.lb.step(fromKg: 5) == 10)
        #expect(WeightUnit.kg.step(fromKg: 2) == 2)
    }

    @Test func steppersStayInRange() {
        var w = Lab.workout([Lab.set(0, 1)])
        let before = w
        w.adjustWeight(Lab.at(0, 0), by: -1, unit: .kg, facts: facts)
        w.adjustReps(Lab.at(0, 0), by: -1, facts: facts)
        #expect(w == before)
        w.adjustReps(Lab.at(0, 0), by: 500, facts: facts)
        w.adjustWeight(Lab.at(0, 0), by: 500, unit: .kg, facts: facts)
        #expect(w.blocks[0].sets[0].fact == SetFact(weightKg: 500, reps: 100))
    }

    @Test func repsAndHoldSteppersKeepTheirIncrements() {
        var w = Lab.workout([Lab.set(60), Lab.set(60)])
        w.adjustReps(Lab.at(0, 0), by: 1, facts: facts)
        #expect(w.column(0, \.reps) == [6, 6])
        var hold = Lab.workout([Lab.set(0, 45), Lab.set(0, 45)], exercise: "plank")
        hold.adjustReps(Lab.at(0, 0), by: 1, facts: facts)
        #expect(hold.column(0, \.reps) == [50, 50])
        hold.adjustReps(Lab.at(0, 0), by: -100, facts: facts)
        #expect(hold.blocks[0].sets[0].reps == 5)
        hold.setReps(Lab.at(0, 0), 999, facts: facts)
        #expect(hold.blocks[0].sets[0].reps == 300)
    }

    @Test func typedWeightRoundsToNearestQuarterAndPropagates() {
        let original = Lab.workout([Lab.set(60, 5), Lab.set(55, 4)])
        var w = original
        w.setWeight(Lab.at(0, 0), typed: 70.3, unit: .kg)
        #expect(w.column(0, \.weightKg) == [70.25, 70.25])
        #expect(w.column(0, \.reps) == [5, 5])
        #expect(w.blocks[0].sets[0].entered == EnteredWeight(value: 70.25, unit: .kg))
        for (typed, kg) in [(70.375, 70.5), (501, 500), (-1, 0)] {
            var other = original
            other.setWeight(Lab.at(0, 0), typed: typed, unit: .kg)
            #expect(other.blocks[0].sets[0].weightKg == kg)
        }
        var lb = original
        lb.setWeight(Lab.at(0, 0), typed: 9999, unit: .lb)
        #expect(lb.blocks[0].sets[0].weightKg <= 500)
    }

    @Test func propagationStopsAtAnEditedSet() {
        let original = Lab.workout([Lab.set(60), Lab.set(60), Lab.set(50, 8, edited: true), Lab.set(50, 8)])
        var typed = original
        typed.setWeight(Lab.at(0, 0), typed: 65, unit: .kg)
        var stepped = original
        stepped.adjustWeight(Lab.at(0, 0), by: 2, unit: .kg, facts: facts)
        for w in [typed, stepped] {
            #expect(w.column(0, \.weightKg) == [65, 65, 50, 50])
        }
        var ticked = original
        ticked.tickLab(0, 0)
        #expect(ticked.column(0, \.weightKg) == [60, 60, 50, 50])
    }

    @Test func completingAnEditedSetCopiesToLaterOpenSetsAndLeavesDoneSetsAlone() {
        var w = Lab.workout([Lab.set(70, 7, edited: true), Lab.set(60, 5, done: 1), Lab.set(60)])
        w.tickLab(0, 0)
        #expect(w.column(0, \.fact) == [SetFact(weightKg: 70, reps: 7), SetFact(weightKg: 60, reps: 5), SetFact(weightKg: 70, reps: 7)])
    }

    @Test func tickingAnUntouchedPrefillKeepsTheLaterSetsOwnPrefill() {
        var w = Lab.workout([Lab.set(60, 8), Lab.set(70, 6), Lab.set(80, 4)])
        w.tickLab(0, 0)
        #expect(w.column(0, \.weightKg) == [60, 70, 80])
    }

    @Test func editingNeverCrossesBlocksAndUnchangedEditsDoNotMarkEdited() {
        var w = Lab.start([Lab.line("squat", 2), Lab.line("bench", 2)])
        let before = w
        w.setWeight(Lab.at(0, 0), typed: 60, unit: .kg)
        w.setWeight(Lab.at(0, 0), typed: .nan, unit: .kg)
        w.setReps(Lab.at(0, 0), 5, facts: facts)
        #expect(w.column(0, \.fact) == before.column(0, \.fact))
        #expect(w.column(0, \.edited) == [false, false])
        #expect(w.blocks[1] == before.blocks[1])
        w.setWeight(Lab.at(0, 0), typed: 80, unit: .kg)
        #expect(w.blocks[1] == before.blocks[1])
    }

    // MARK: quick entry

    @Test func quickEntryFillsOpenSetsInOrderAndAppendsWhenNeeded() {
        var w = Lab.start()
        w.tickLab(0, 1)
        let existing = w.blocks[0].sets[1]
        let input = [SetFact(weightKg: 65, reps: 8), SetFact(weightKg: 70, reps: 7), SetFact(weightKg: 75, reps: 6)]
        w.logLab(0, input)
        let sets = w.blocks[0].sets
        #expect(sets.count == 4)
        #expect(sets[1] == existing)
        #expect([sets[0], sets[2], sets[3]].map(\.fact) == input)
        #expect(sets.allSatisfy { $0.isDone })
        #expect([sets[0], sets[2], sets[3]].allSatisfy { $0.edited })
        #expect(sets.map(\.doneSeq) == [2, 1, 3, 4])
    }

    @Test func quickEntryAppendsToAFullOrEmptyBlock() {
        var full = Lab.start([Lab.line("squat", 1)])
        full.tickLab(0, 0)
        full.logLab(0, [SetFact(weightKg: 65, reps: 5)])
        #expect(full.blocks[0].sets.count == 2)
        #expect(full.blocks[0].sets[1].isDone && full.blocks[0].sets[1].edited)
        var empty = Lab.start([Lab.line("squat", 0)])
        empty.logLab(0, [SetFact(weightKg: 65, reps: 5)])
        #expect(empty.column(0, \.fact) == [SetFact(weightKg: 65, reps: 5)])
        #expect(empty.blocks[0].sets[0].entered == EnteredWeight(value: 65, unit: .kg))
    }

    @Test func quickEntryInPoundsConvertsAndKeepsTheTypedValue() {
        var w = Lab.start([Lab.line("squat", 1)])
        w.logLab(0, [SetFact(weightKg: 135, reps: 5)], unit: .lb)
        #expect(w.blocks[0].sets[0].entered == EnteredWeight(value: 135, unit: .lb))
        #expect(w.blocks[0].sets[0].weightKg == WeightUnit.lb.toKg(135))
    }

    @Test func quickEntryMergesRecordsWithoutDuplicates() {
        let facts = Lab.facts(history: ["squat": [SetFact(weightKg: 60, reps: 5)]])
        var w = Lab.start(facts: facts)
        let result = w.logLab(0, [SetFact(weightKg: 60, reps: 6), SetFact(weightKg: 65, reps: 5)], facts)
        #expect(result.records == [.e1rm, .repsAtWeight, .weight])
        #expect(result.restSeconds == 150)
        #expect(result.next == Lab.at(0, 2))
    }

    @Test func quickEntryReturnsFinalRestAndNextSetAcrossBlocks() {
        var facts = facts
        facts["squat"]?.restSeconds = 180
        var w = Lab.start([Lab.line("squat", 1), Lab.line("pushup", 1)], facts: facts)
        let result = w.logLab(0, [SetFact(weightKg: 60, reps: 5), SetFact(weightKg: 65, reps: 5)], facts)
        #expect(result.restSeconds == 180)
        #expect(result.next == Lab.at(1, 0))
        let last = w.logLab(1, [SetFact(weightKg: 0, reps: 10)], facts)
        #expect(last.restSeconds == nil && last.next == nil)
    }

    @Test func emptyInputAndInvalidBlockLeaveStateAlone() {
        var w = Lab.start()
        let before = w
        #expect(w.logLab(0, []) == TickResult())
        #expect(w.logLab(9, [SetFact(weightKg: 60, reps: 5)]) == TickResult())
        #expect(w == before)
    }

    @Test func quickEntryRespectsEditedPropagationBarriers() {
        var w = Lab.start([Lab.line("squat", 4)])
        w.setWeight(Lab.at(0, 2), typed: 50, unit: .kg)
        w.logLab(0, [SetFact(weightKg: 70, reps: 8)])
        #expect(w.column(0, \.weightKg) == [70, 70, 50, 50])
        #expect(!w.blocks[0].sets[1].edited && w.blocks[0].sets[2].edited && !w.blocks[0].sets[3].isDone)
    }

    @Test func quietQuickEntryCreatesNoRecords() {
        var w = Lab.start(quiet: true)
        #expect(w.logLab(0, [SetFact(weightKg: 60, reps: 5), SetFact(weightKg: 70, reps: 5)]).records.isEmpty)
    }

    @Test func quickEntryCopiesInputRpeAndClearsOldOpenRatings() {
        var w = Lab.workout([Lab.set(60, rpe: 9), Lab.set(60, rpe: 9.5), Lab.set(60)])
        w.logLab(0, [SetFact(weightKg: 65, reps: 6, rpe: 8.5), SetFact(weightKg: 65, reps: 5)])
        #expect(w.column(0, \.rpe) == [8.5, nil, nil])
    }

    @Test func appendingAfterARatedSetNeverCopiesItsRpe() {
        var w = Lab.workout([Lab.set(60, rpe: 9, done: 1)])
        w.logLab(0, [SetFact(weightKg: 60, reps: 4), SetFact(weightKg: 60, reps: 3, rpe: 8)])
        #expect(w.column(0, \.rpe) == [9, nil, 8])
    }

    // MARK: sets and moves

    @Test func addSetCopiesTheLastSetOpenUpToTwenty() {
        var w = Lab.workout([Lab.set(60, 8, rpe: 9, edited: true, done: 1)])
        let ids = Lab.Ids()
        w.addSet(block: 0, newId: ids.next)
        let added = w.blocks[0].sets[1]
        #expect(added.fact == SetFact(weightKg: 60, reps: 8) && !added.isDone && !added.edited)
        for _ in 0..<40 {
            w.addSet(block: 0, newId: ids.next)
        }
        #expect(w.blocks[0].sets.count == 20)
    }

    @Test func removingSetsRejudgesAndTheLastOneRemovesTheBlock() {
        var w = Lab.start([Lab.line("squat", 2, kg: 30), Lab.line("pushup", 1)])
        w.tickLab(0, 0)
        w.setWeight(Lab.at(0, 1), typed: 35, unit: .kg)
        w.tickLab(0, 1)
        w.removeSet(Lab.at(0, 0), facts: facts)
        #expect(w.blocks[0].sets.count == 1 && w.blocks[0].sets[0].records.isEmpty)
        w.removeSet(Lab.at(0, 0), facts: facts)
        #expect(w.slugs == ["pushup"])
    }

    @Test func swapWithNoDoneSetsReplaces() {
        var w = Lab.start([Lab.line("squat"), Lab.line("pushup")])
        let ids = Lab.Ids()
        w.swap(block: 0, to: "rdl", facts: facts, newId: ids.next)
        #expect(w.slugs == ["rdl", "pushup"])
        #expect(w.column(0, \.fact) == Array(repeating: SetFact(weightKg: 50, reps: 8), count: 3))
    }

    @Test func swapAfterOneDoneSplits() {
        var w = Lab.start([Lab.line("squat"), Lab.line("pushup")])
        w.tickLab(0, 0)
        let ids = Lab.Ids()
        w.swap(block: 0, to: "rdl", facts: facts, newId: ids.next)
        #expect(w.slugs == ["squat", "rdl", "pushup"])
        #expect(w.blocks[0].sets.count == 1 && w.blocks[0].sets[0].isDone)
        #expect(w.blocks[1].sets.count == 2)
    }

    @Test func swapOfAFinishedBlockAddsOneSetAndUnknownMovesDoNothing() {
        var w = Lab.start([Lab.line("squat", 1)])
        w.tickLab(0, 0)
        let before = w
        w.swap(block: 0, to: "nope", facts: facts) { "x" }
        #expect(w == before)
        w.swap(block: 0, to: "rdl", facts: facts) { "x" }
        #expect(w.blocks[1].sets.count == 1)
    }

    @Test func addMovePlankAndNoDuplicates() {
        var w = Lab.start()
        let ids = Lab.Ids()
        w.addMove("plank", sets: 3, facts: facts, newId: ids.next)
        w.addMove("plank", sets: 3, facts: facts, newId: ids.next)
        w.addMove("nope", sets: 3, facts: facts, newId: ids.next)
        #expect(w.slugs == ["squat", "plank"])
        #expect(w.column(1, \.reps) == [45, 45, 45])
    }

    @Test func holdFollowsItsBlockThroughMovesRemovalsAndSwaps() {
        var w = Lab.start([Lab.line("squat"), Lab.line("bench"), Lab.line("plank")])
        w.startHold(Lab.at(2, 1), now: Lab.now)
        w.moveBlock(from: 2, to: 0)
        #expect(w.slugs == ["plank", "squat", "bench"])
        #expect(w.hold?.block == 0)
        w.moveBlock(from: 1, to: 0)
        #expect(w.hold?.block == 1)
        w.removeMove(block: 0, facts: facts)
        #expect(w.hold?.block == 0)
        w.removeSet(Lab.at(0, 0), facts: facts)
        #expect(w.hold?.set == 0)
        w.removeSet(Lab.at(0, 0), facts: facts)
        #expect(w.hold == nil)
        w.startHold(Lab.at(0, 0), now: Lab.now)
        w.swap(block: 0, to: "rdl", facts: facts) { "x" }
        #expect(w.hold == nil)
    }

    @Test func swappingAnEarlierBlockWithDoneSetsShiftsTheHold() {
        var w = Lab.start([Lab.line("squat"), Lab.line("plank")])
        w.tickLab(0, 0)
        w.startHold(Lab.at(1, 0), now: Lab.now)
        w.swap(block: 0, to: "rdl", facts: facts) { "x" }
        #expect(w.hold?.block == 2)
    }
}
