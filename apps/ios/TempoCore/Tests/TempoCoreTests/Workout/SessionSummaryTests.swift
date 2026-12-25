import Foundation
import Testing
@testable import TempoCore

struct WorkoutSummaryTests {
    let squatHistory = Lab.facts(history: ["squat": [SetFact(weightKg: 60, reps: 5)]])

    @Test func summaryRebuildsRecordKindsInTickOrderUsingCurrentRules() {
        var w = Lab.start(facts: squatHistory, planName: "Full body")
        w.logLab(0, [SetFact(weightKg: 60, reps: 6)], squatHistory)
        w.blocks[0].sets[0].records = []
        let summary = w.summaryLab(squatHistory)
        #expect(summary.bests.map(\.kind) == [.e1rm, .repsAtWeight])
        #expect(summary.bests.map(\.exercise) == ["squat", "squat"])
        #expect(summary.planName == "Full body")
        #expect(summary.sessionId == "w")
    }

    @Test func summaryComparesTheMostRecentMatchingPlanBeforeConsideringOverlap() {
        var w = Lab.start(planName: "Full body")
        w.logLab(0, Array(repeating: SetFact(weightKg: 60, reps: 5), count: 3))
        let rows = [
            Lab.row("a", "2026-11-20", plan: "Full body", ["squat"], volume: 200, sets: 1, reps: 5),
            Lab.row("c", "2026-11-25", plan: "Full body", ["bench"], volume: 250, sets: 2, reps: 10),
            Lab.row("b", "2026-11-27", plan: "Other", ["squat"], volume: 500, sets: 3, reps: 20),
        ]
        let comparison = w.summaryLab(earlier: rows).comparison
        #expect(comparison == SummaryComparison(localDay: LocalDay("2026-11-25")!, planName: "Full body", volumeKg: 650, sets: 1, reps: 5))
    }

    @Test func summaryOverlapFallbackRequiresAtLeastHalfTheCurrentExercises() {
        var w = Lab.start([Lab.line("squat", 1), Lab.line("bench", 1), Lab.line("pushup", 1)], planName: "New")
        for block in 0...2 {
            w.tickLab(block, 0)
        }
        let rows = [
            Lab.row("a", "2026-01-01", plan: "Enough", ["squat", "bench"]),
            Lab.row("b", "2026-01-02", plan: "Too little", ["squat"]),
        ]
        #expect(w.summaryLab(earlier: rows).comparison?.planName == "Enough")
    }

    @Test func nilPlansUseOverlapRatherThanMatchingAllNilPlans() {
        var w = Lab.start([Lab.line("squat", 1)])
        w.tickLab(0, 0)
        let rows = [Lab.row("a", "2026-01-01", plan: nil, ["squat"]), Lab.row("b", "2026-01-02", plan: nil, ["bench"])]
        #expect(w.summaryLab(earlier: rows).comparison?.localDay == LocalDay("2026-01-01"))
    }

    @Test func summaryComparisonIsNilWithNoRelatedEarlierSession() {
        var w = Lab.start([Lab.line("squat", 1)])
        w.tickLab(0, 0)
        let rows = [
            Lab.row("a", "2026-01-01", plan: "Other", ["bench"]),
            Lab.row("future", "2030-01-01", plan: nil, ["squat"]),
            Lab.row("w", "2026-01-01", plan: nil, ["squat"]),
        ]
        #expect(w.summaryLab(earlier: rows).comparison == nil)
    }

    @Test func overlapAcceptsExactlyHalfAndLatestSameDaySessionWithNegativeDifferences() {
        var w = Lab.start([Lab.line("squat", 1, reps: 5, kg: 60), Lab.line("pushup", 1)])
        w.tickLab(0, 0)
        w.tickLab(1, 0)
        let rows = [
            Lab.row("a", "2026-01-01", plan: "Earlier", ["squat"], volume: 700, sets: 4, reps: 20),
            Lab.row("b", "2026-01-01", plan: "Latest", ["squat"], volume: 1000, sets: 5, reps: 30),
        ]
        let comparison = w.summaryLab(earlier: rows).comparison
        #expect(comparison?.planName == "Latest")
        #expect(comparison?.volumeKg == -700)
        #expect(comparison?.sets == -3)
        #expect(comparison?.reps == -15)
    }

    @Test func bodyweightSessionHeroIsReps() {
        var w = Lab.start([Lab.line("pushup", 1)])
        w.tickLab(0, 0)
        let summary = w.summaryLab(after: 0.001)
        #expect(summary.hero == .reps(10))
        #expect(summary.minutes == 1)
    }

    @Test func holdOnlySessionHeroIsSecondsAndRepsExcludeThem() {
        var w = Lab.start([Lab.line("plank", 1)])
        w.tickLab(0, 0)
        let summary = w.summaryLab()
        #expect(summary.hero == .seconds(45))
        #expect(summary.reps == 0 && summary.holdSeconds == 45 && summary.volumeKg == 0)
    }

    @Test func volumeHeroAndAssistedAddsNoVolume() {
        var w = Lab.start([Lab.line("squat", 1), Lab.line("apullup", 1)])
        w.tickLab(0, 0)
        w.tickLab(1, 0)
        let summary = w.summaryLab()
        #expect(summary.hero == .volume(kg: 300))
        #expect(summary.volumeKg == 300 && summary.sets == 2 && summary.reps == 13)
        #expect(summary.exercises == ["squat", "apullup"])
    }

    @Test func summaryHeroIsTheRealNumber() {
        var w = Lab.start(facts: squatHistory)
        w.setWeight(Lab.at(0, 0), typed: 70, unit: .kg)
        w.tickLab(0, 0, squatHistory)
        #expect(w.summaryLab(squatHistory).hero == .best(exercise: "squat", weightKg: 70, upKg: 10))
    }

    @Test func secondBestWithinFirstWorkoutHasAGainAfterReload() throws {
        var w = Lab.start([Lab.line("squat", 3, kg: 30)])
        w.tickLab(0, 0)
        w.setWeight(Lab.at(0, 1), typed: 35, unit: .kg)
        w.tickLab(0, 1)
        w = try JSONDecoder().decode(OpenWorkout.self, from: JSONEncoder().encode(w))
        #expect(w.summaryLab().hero == .best(exercise: "squat", weightKg: 35, upKg: 5))
        w.tickLab(0, 2)
        w.untick(Lab.at(0, 2), facts: Lab.facts())
        #expect(w.summaryLab().hero == .best(exercise: "squat", weightKg: 35, upKg: 5))
    }

    @Test func theGainIsAgainstTheBestFromBeforeTheSession() {
        let before = Lab.facts(history: ["squat": [SetFact(weightKg: 80, reps: 5)]])
        var w = Lab.start([Lab.line("squat", 2)], facts: before)
        w.setWeight(Lab.at(0, 0), typed: 82.5, unit: .kg)
        w.tickLab(0, 0, before)
        w.setWeight(Lab.at(0, 1), typed: 85, unit: .kg)
        w.tickLab(0, 1, before)
        #expect(w.summaryLab(before).hero == .best(exercise: "squat", weightKg: 85, upKg: 5))
    }

    @Test func finishRoundsMinutesAndCountsOneSet() {
        var w = Lab.start()
        w.tickLab(0, 0)
        let summary = w.summaryLab(after: 90)
        #expect(summary.minutes == 2 && summary.sets == 1)
    }

    @Test func outOfOrderTicksCountOneRecord() {
        var w = Lab.start([Lab.line("squat", 2)], facts: squatHistory)
        w.setWeight(Lab.at(0, 0), typed: 100, unit: .kg)
        w.setWeight(Lab.at(0, 1), typed: 110, unit: .kg)
        w.tickLab(0, 1, squatHistory)
        w.tickLab(0, 0, squatHistory)
        let summary = w.summaryLab(squatHistory)
        #expect(summary.bests.count == 1)
        #expect(summary.bests.first?.fact.weightKg == 110)
    }

    @Test func summaryAveragesOnlyRatedDoneSets() {
        var w = Lab.workout([Lab.set(60), Lab.set(60), Lab.set(60), Lab.set(60, rpe: 10)])
        w.logLab(0, [SetFact(weightKg: 60, reps: 5, rpe: 8), SetFact(weightKg: 60, reps: 5, rpe: 8.5), SetFact(weightKg: 60, reps: 5)])
        let summary = w.summaryLab()
        #expect(summary.averageRpe == 8.3)
        #expect(summary.ratedSets == 2)
    }

    @Test func unratedSummaryKeepsNilAverageAndZeroCount() {
        var w = Lab.workout([Lab.set(60)])
        w.tickLab(0, 0)
        #expect(w.summaryLab().averageRpe == nil)
        #expect(w.summaryLab().ratedSets == 0)
    }

    @Test func summaryRoundsADecimalHalfwayAverageUpward() {
        var w = Lab.workout(Array(repeating: Lab.set(60), count: 10))
        for i in 0..<10 {
            w.setRpe(Lab.at(0, i), i < 7 ? 8.5 : 8)
            w.tickLab(0, i)
        }
        #expect(w.summaryLab().averageRpe == 8.4)
    }

    // MARK: next time

    func done(_ kg: Double = 60, _ rpe: Double? = 7, seq: Int = 1) -> DraftSet {
        Lab.set(kg, rpe: rpe, done: seq)
    }

    func workout(_ blocks: [(String, [DraftSet])]) -> OpenWorkout {
        var w = Lab.start()
        w.blocks = blocks.enumerated().map { WorkoutBlock(id: "b\($0.offset)", exercise: $0.element.0, sets: $0.element.1) }
        return w
    }

    @Test func rpeBumpsNeedAllHeaviestDoneSetsRatedAtMostSeven() {
        for (ratings, expected) in [([6.5, 7.0], 1), ([7.0, 7.5], 0), ([7.0, nil], 0)] as [([Double?], Int)] {
            let w = workout([("squat", [done(50, 10)] + ratings.map { done(60, $0) } + [Lab.set(80, rpe: 10)])])
            let next = w.nextTime(feel: "Good", facts: Lab.facts())
            #expect(next.count == expected)
            if expected == 1 {
                #expect(next == [NextTime(exercise: "squat", kg: 2.5, why: "rpe", topRpe: 7)])
            }
        }
        #expect(workout([("squat", [Lab.set(60, rpe: 7)])]).nextTime(feel: nil, facts: Lab.facts()).isEmpty)
    }

    @Test func rpeBumpsUseEquipmentAndCustomWeightSteps() {
        var facts = Lab.facts()
        let w = workout([("curl", [done(10)])])
        #expect(w.nextTime(feel: nil, facts: facts).first?.kg == 2)
        facts["curl"]?.weightStepKg = 1.25
        #expect(w.nextTime(feel: nil, facts: facts).first?.kg == 1.25)
    }

    @Test func rpeBumpsSkipAssistanceHoldsBodyweightAndZeroLoad() {
        let slugs = ["apullup", "plank", "pushup", "squat", "unknown"]
        let w = workout(slugs.map { ($0, [done($0 == "squat" ? 0 : 60)]) })
        #expect(w.nextTime(feel: nil, facts: Lab.facts()).isEmpty)
    }

    @Test func rpeBumpsConsiderRepeatedExerciseBlocksTogether() {
        let w = workout([("squat", [done()]), ("squat", [done(60, nil)])])
        #expect(w.nextTime(feel: nil, facts: Lab.facts()).isEmpty)
    }

    @Test func easyWinsOnTheHeaviestMoveInWorkoutOrder() {
        var facts = Lab.facts()
        facts["bench"]?.weightStepKg = 1
        let w = workout([("squat", [done(80, 8)]), ("bench", [done(60)])])
        #expect(w.nextTime(feel: "Easy", facts: facts) == [
            NextTime(exercise: "squat", kg: 2.5, why: "easy"), NextTime(exercise: "bench", kg: 1, why: "rpe", topRpe: 7),
        ])
        #expect(w.nextTime(feel: "Hard", facts: facts).map(\.exercise) == ["bench"])
    }

    @Test func feelEasyWithNoRatingsBumpsTheHeaviestLift() {
        var w = Lab.start([Lab.line("squat"), Lab.line("pushup")])
        w.tickLab(0, 0)
        #expect(w.nextTime(feel: "Easy", facts: Lab.facts()) == [NextTime(exercise: "squat", kg: 2.5, why: "easy")])
    }

    @Test func quietSessionsGiveNoBumps() {
        var w = Lab.start(quiet: true)
        w.tickLab(0, 0)
        #expect(w.nextTime(feel: "Easy", facts: Lab.facts()).isEmpty)
    }
}
