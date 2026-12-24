import Foundation
import Testing
@testable import TempoCore

struct WorkoutStartTests {
    @Test func startBuildsKeptBlocksOnly() {
        let w = Lab.start([Lab.line("squat"), Lab.line("bench", kept: false), Lab.line("unknown"), Lab.line("pushup", 2)])
        #expect(w.slugs == ["squat", "pushup"])
        #expect(w.blocks[0].sets.count == 3)
        #expect(w.blocks[1].sets.count == 2)
        #expect(w.nextSeq == 1)
        #expect(w.timeZone == "UTC" || w.timeZone == "GMT")
        #expect(Set(w.blocks.flatMap { [$0.id] + $0.sets.map(\.id) }).count == 7)
    }

    @Test func planWeightAndRepsTakePriorityForEachSet() {
        let facts = Lab.facts(history: ["squat": [SetFact(weightKg: 80, reps: 9)]])
        let w = Lab.start([Lab.line("squat", reps: 6, kg: 50)], facts: facts)
        #expect(w.column(0, \.fact) == Array(repeating: SetFact(weightKg: 50, reps: 6), count: 3))
    }

    @Test func lastNonquietSessionSuppliesCorrespondingSetsThenItsLastSet() {
        let facts = Lab.facts(history: ["squat": [SetFact(weightKg: 70, reps: 7), SetFact(weightKg: 65, reps: 6, rpe: 9.5)]])
        let w = Lab.start(facts: facts)
        #expect(w.column(0, \.fact) == [SetFact(weightKg: 70, reps: 7), SetFact(weightKg: 65, reps: 6), SetFact(weightKg: 65, reps: 6)])
    }

    @Test func weightAndRepsFallBackIndependently() {
        let facts = Lab.facts(history: ["squat": [SetFact(weightKg: 70, reps: 7)]])
        #expect(Lab.start([Lab.line("squat", 1, kg: 40)], facts: facts).column(0, \.fact) == [SetFact(weightKg: 40, reps: 7)])
        #expect(Lab.start([Lab.line("squat", 1, reps: 4)], facts: facts).column(0, \.fact) == [SetFact(weightKg: 70, reps: 4)])
    }

    @Test func missingLiftHistoryFallsBackToPositiveBestThenBase() {
        var facts = Lab.facts()
        facts["squat"]?.bestKg = 90
        #expect(Lab.start([Lab.line("squat", 1)], facts: facts).column(0, \.fact) == [SetFact(weightKg: 90, reps: 5)])
        facts["squat"]?.bestKg = 0
        #expect(Lab.start([Lab.line("squat", 1)], facts: facts).column(0, \.fact) == [SetFact(weightKg: 60, reps: 5)])
    }

    @Test func explicitZeroPlanAndLastSessionWeightsAreRetained() {
        let facts = Lab.facts(history: ["squat": [SetFact(weightKg: 0, reps: 8)]])
        #expect(Lab.start([Lab.line("squat", 1)], facts: facts).blocks[0].sets[0].weightKg == 0)
        #expect(Lab.start([Lab.line("squat", 1, kg: 0)], facts: facts).blocks[0].sets[0].weightKg == 0)
        #expect(Lab.start([Lab.line("pushup", 1, kg: 90)]).blocks[0].sets[0].weightKg == 0)
    }

    @Test func bumpAndQuietReductionApplyAfterEveryWeightSource() {
        var facts = Lab.facts()
        facts["squat"]?.bumpKg = 2.5
        #expect(Lab.start([Lab.line("squat", 1, kg: 80)], facts: facts, quiet: true).blocks[0].sets[0].weightKg == 75)
        #expect(Lab.start([Lab.line("squat", 1)], facts: facts, quiet: true).blocks[0].sets[0].weightKg == 57.5)
        facts["squat"]?.bestKg = 80
        #expect(Lab.start([Lab.line("squat", 1)], facts: facts, quiet: true).blocks[0].sets[0].weightKg == 75)
    }

    @Test func enteredWeightFollowsThePlanLineUnlessThePrefillChangedIt() {
        let entered = EnteredWeight(value: 135, unit: .lb)
        let w = Lab.start([Lab.line("squat", 2, kg: entered.kg, entered: entered)])
        #expect(w.column(0, \.entered) == [entered, entered])
        #expect(w.column(0, \.weightKg) == [entered.kg, entered.kg])
        var facts = Lab.facts()
        facts["squat"]?.bumpKg = 2.5
        #expect(Lab.start([Lab.line("squat", 1, kg: entered.kg, entered: entered)], facts: facts).blocks[0].sets[0].entered == nil)
    }

    @Test func workoutSurvivesJSONRestartWithHold() throws {
        var w = Lab.start([Lab.line("squat"), Lab.line("plank", 1)])
        w.setWeight(Lab.at(0, 0), typed: 70, unit: .kg)
        w.tickLab(0, 0)
        w.startHold(Lab.at(1, 0), now: Lab.now)
        let decoded = try JSONDecoder().decode(OpenWorkout.self, from: JSONEncoder().encode(w))
        #expect(decoded == w)
    }

    @Test func progressNextSetAndSlugs() {
        var w = Lab.start([Lab.line("squat"), Lab.line("pushup")])
        w.tickLab(0, 0)
        #expect(w.progress == WorkoutProgress(done: 1, total: 6))
        #expect(w.nextSet == Lab.at(0, 1))
    }
}
