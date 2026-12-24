import Foundation
import Testing
@testable import TempoCore

struct WorkoutTickTests {
    let baseline = Lab.facts(history: ["squat": [SetFact(weightKg: 60, reps: 5)]])

    @Test func restShowsAfterASet() {
        var w = Lab.start([Lab.line("squat"), Lab.line("pushup")])
        let result = w.tickLab(0, 0)
        #expect(result.restSeconds == 150)
        #expect(result.next == Lab.at(0, 1))
        #expect(w.blocks[0].sets[0].doneDay == Lab.today)
        #expect(w.blocks[0].sets[0].doneAt == 1_800_000_000_000)
        #expect(w.blocks[0].sets[0].doneSeq == 1)
    }

    @Test func doneSetIsLockedAndBadPositionsDoNothing() {
        var w = Lab.start()
        w.tickLab(0, 0)
        let before = w
        #expect(w.tickLab(0, 0) == TickResult())
        w.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: Lab.facts())
        w.adjustReps(Lab.at(0, 0), by: 1, facts: Lab.facts())
        w.setWeight(Lab.at(0, 0), typed: 200, unit: .kg)
        w.setReps(Lab.at(0, 0), 9, facts: Lab.facts())
        w.startHold(Lab.at(0, 0), now: Lab.now)
        #expect(w == before)
        for at in [Lab.at(-1, 0), Lab.at(1, 0), Lab.at(0, -1), Lab.at(0, 3), Lab.at(.max, .max)] {
            #expect(w.tick(at, facts: Lab.facts(), today: Lab.today, now: Lab.now) == TickResult())
            w.untick(at, facts: Lab.facts())
            w.adjustWeight(at, by: 1, unit: .kg, facts: Lab.facts())
            w.adjustReps(at, by: 1, facts: Lab.facts())
            w.setWeight(at, typed: 1, unit: .kg)
            w.setReps(at, 1, facts: Lab.facts())
            w.setRpe(at, 8)
            w.removeSet(at, facts: Lab.facts())
            w.startHold(at, now: Lab.now)
        }
        w.removeMove(block: 4, facts: Lab.facts())
        w.addSet(block: -1) { "x" }
        w.swap(block: 9, to: "rdl", facts: Lab.facts()) { "x" }
        w.moveBlock(from: 0, to: 5)
        #expect(w.logLab(7, [SetFact(weightKg: 1, reps: 1)]) == TickResult())
        #expect(w == before)
    }

    @Test func completeSetAwardsEveryKindButCountsEachRecordSetOnce() {
        var w = Lab.start(facts: baseline)
        w.setReps(Lab.at(0, 0), 6, facts: baseline)
        let result = w.tickLab(0, 0, baseline)
        #expect(result.records == [.e1rm, .repsAtWeight])
        #expect(w.blocks[0].sets[0].records == [.e1rm, .repsAtWeight])
    }

    @Test func firstLogIgnoresBestsAloneAndLaterTicksEstablishRecords() {
        var facts = Lab.facts()
        facts["squat"]?.bestKg = 60
        var w = Lab.start(facts: facts)
        w.setWeight(Lab.at(0, 0), typed: 70, unit: .kg)
        #expect(w.tickLab(0, 0, facts).records.isEmpty)
        w.setReps(Lab.at(0, 1), 6, facts: facts)
        #expect(w.tickLab(0, 1, facts).records.first == .e1rm)
    }

    @Test func firstPositiveWeightedSetIsNoRecordButLaterHeavierIs() {
        var w = Lab.start([Lab.line("squat", 2, kg: 30)])
        #expect(w.tickLab(0, 0).records.isEmpty)
        w.setWeight(Lab.at(0, 1), typed: 35, unit: .kg)
        #expect(w.tickLab(0, 1).records == [.weight])
    }

    @Test func untickingTheFirstSetLeavesTheRemainingOneAsBaseline() {
        var w = Lab.start([Lab.line("squat", 2, kg: 30)])
        w.tickLab(0, 0)
        w.setWeight(Lab.at(0, 1), typed: 35, unit: .kg)
        w.tickLab(0, 1)
        w.untick(Lab.at(0, 0), facts: Lab.facts())
        #expect(w.blocks[0].sets[1].records.isEmpty)
        #expect(!w.blocks[0].sets[0].isDone)
    }

    @Test func untickUndoesTheSetAndTheBest() {
        var w = Lab.start(facts: baseline)
        w.setWeight(Lab.at(0, 0), typed: 70.3, unit: .kg)
        #expect(w.tickLab(0, 0, baseline).records == [.weight])
        w.untick(Lab.at(0, 0), facts: baseline)
        let set = w.blocks[0].sets[0]
        #expect(set.records.isEmpty && set.doneSeq == nil && set.doneDay == nil && set.doneAt == nil)
        w.untick(Lab.at(0, 0), facts: baseline)
        #expect(w.blocks[0].sets[0] == set)
    }

    @Test func undoReplaysRepsRecordsInTickOrderAfterJSONRestart() throws {
        let facts = Lab.facts(history: ["pushup": [SetFact(weightKg: 0, reps: 5)]])
        var w = Lab.start([Lab.line("pushup")], facts: facts)
        w.setReps(Lab.at(0, 0), 8, facts: facts)
        w.setReps(Lab.at(0, 1), 10, facts: facts)
        w.tickLab(0, 1, facts)
        w.tickLab(0, 0, facts)
        #expect(w.blocks[0].sets[0].records.isEmpty)
        w = try JSONDecoder().decode(OpenWorkout.self, from: JSONEncoder().encode(w))
        w.untick(Lab.at(0, 1), facts: facts)
        #expect(w.blocks[0].sets[0].records == [.reps])
        #expect(w.blocks[0].sets[1].records.isEmpty)
    }

    @Test func assistedAndHoldRecords() {
        for (slug, before, reps, kind) in [("apullup", SetFact(weightKg: 30, reps: 8), 9, RecordKind.reps), ("plank", SetFact(weightKg: 0, reps: 45), 50, .hold)] {
            let facts = Lab.facts(history: [slug: [before]])
            var w = Lab.start([Lab.line(slug)], facts: facts)
            w.setReps(Lab.at(0, 0), reps, facts: facts)
            #expect(w.tickLab(0, 0, facts).records == [kind])
            #expect(w.summaryLab(facts).bests.map(\.kind) == [kind])
        }
    }

    @Test func quietWorkoutsAndQuietDaysProduceNoRecords() {
        var w = Lab.start(facts: baseline, quiet: true)
        w.setWeight(Lab.at(0, 0), typed: 100, unit: .kg)
        #expect(w.tickLab(0, 0, baseline).records.isEmpty)
        w.untick(Lab.at(0, 0), facts: baseline)
        w.tickLab(0, 0, baseline)
        #expect(w.blocks[0].sets[0].records.isEmpty)
        #expect(w.summaryLab(baseline).bests.isEmpty)
        #expect(w.summaryLab(baseline).quiet)
    }

    @Test func zeroWeightSetIsNoRecord() {
        var w = Lab.start(facts: baseline)
        w.setWeight(Lab.at(0, 0), typed: 0, unit: .kg)
        #expect(w.tickLab(0, 0, baseline).records.isEmpty)
    }

    @Test func tickAfterMidnightLandsInTheCurrentDay() {
        var w = Lab.start()
        w.tickLab(0, 0)
        w.tick(Lab.at(0, 1), facts: Lab.facts(), today: Lab.today + 1, now: Lab.now)
        #expect(w.column(0, \.doneDay) == [Lab.today, Lab.today + 1, nil])
    }

    @Test func nothingLeftGivesNoRest() {
        var w = Lab.start([Lab.line("squat", 1)])
        let result = w.tickLab(0, 0)
        #expect(result.restSeconds == nil && result.next == nil)
    }

    // MARK: ratings

    @Test func ratingDoneAndOpenSetsChangesOnlyTheSelectedRating() {
        let original = Lab.workout([Lab.set(60, done: 1), Lab.set(55, 6, edited: true), Lab.set(50, 7)])
        for index in 0...1 {
            var w = original
            w.setRpe(Lab.at(0, index), 8.3)
            var expected = original
            expected.blocks[0].sets[index].rpe = 8.5
            #expect(w == expected)
            w.setRpe(Lab.at(0, index), nil)
            #expect(w == original)
        }
    }

    @Test func ratingClampsAndInvalidRatingsClear() {
        var w = Lab.workout([Lab.set(60)])
        w.setRpe(Lab.at(0, 0), -2)
        #expect(w.blocks[0].sets[0].rpe == 1)
        w.setRpe(Lab.at(0, 0), 20)
        #expect(w.blocks[0].sets[0].rpe == 10)
        w.setRpe(Lab.at(0, 0), .nan)
        #expect(w.blocks[0].sets[0].rpe == nil)
        w.setRpe(Lab.at(0, 0), .infinity)
        #expect(w.blocks[0].sets[0].rpe == nil)
        #expect(!w.blocks[0].sets[0].edited)
    }

    @Test func undoAndRetickPreserveRpe() {
        var w = Lab.workout([Lab.set(60, rpe: 8.5)])
        w.tickLab(0, 0)
        w.untick(Lab.at(0, 0), facts: Lab.facts())
        #expect(w.blocks[0].sets[0].rpe == 8.5)
        w.tickLab(0, 0)
        #expect(w.blocks[0].sets[0].rpe == 8.5)
    }

    @Test func typingSteppingAndCompletingEditedSetsNeverPropagateRpe() {
        let original = Lab.workout([Lab.set(60, rpe: 8.5, edited: true), Lab.set(55, 4), Lab.set(50, 3, rpe: 7)])
        var typed = original
        typed.setWeight(Lab.at(0, 0), typed: 70, unit: .kg)
        var stepped = original
        stepped.adjustReps(Lab.at(0, 0), by: 1, facts: Lab.facts())
        var ticked = original
        ticked.tickLab(0, 0)
        for w in [typed, stepped, ticked] {
            #expect(w.column(0, \.rpe) == [8.5, nil, 7])
        }
    }
}
