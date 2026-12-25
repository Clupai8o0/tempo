import Foundation
import Testing
@testable import TempoCore

struct DialTests {
    let facts = Lab.facts()

    @Test func stopsAreTheOnesTheSteppersReach() {
        let scale = DialScale(start: 82.5, step: 2.5, bounds: 0...500)
        #expect(scale.value(at: 0) == 82.5)
        #expect(scale.value(at: 1) == 85)
        #expect(scale.stops == -33...167)
        #expect(scale.value(at: -33) == 0)
        #expect(scale.value(at: 167) == 500)
        #expect(scale.stop(for: 100) == 7)
        #expect(scale.stop(for: 83) == nil)
    }

    @Test func theEndsAreStopsEvenOffTheStep() {
        let scale = DialScale(start: 12, step: 5, bounds: 0...20)
        #expect(scale.stops.map(scale.value) == [0, 2, 7, 12, 17, 20])
        #expect(scale.stop(for: 0) == -3)
        #expect(scale.stop(for: 20) == 2)
        #expect(DialScale(start: 0, step: 2.5, bounds: 0...500).stops.lowerBound == 0)
    }

    @Test func roundNumbersAreWritten() {
        func written(_ start: Double, _ step: Double, _ top: Double = 500) -> [Double] {
            let scale = DialScale(start: start, step: step, bounds: 0...top)
            return Array(scale.stops.filter(scale.isWritten).map(scale.value).prefix(3))
        }
        #expect(written(82.5, 2.5) == [0, 10, 20])
        #expect(written(8, 1, 100) == [0, 5, 10])
        #expect(written(22, 2) == [0, 10, 20])
        #expect(written(45, 5, 300) == [0, 20, 40])
        // Never a round number: it still writes every fourth one.
        #expect(written(1, 2.5) == [1, 11, 21])
    }

    @Test func nonsenseStillMakesADial() {
        #expect(DialScale(start: .nan, step: 0, bounds: 0...10).stops == 0...10)
        #expect(DialScale(start: 900, step: 1, bounds: 0...10).start == 10)
        #expect(DialScale(start: 0.3, step: 0.1, bounds: 0...1).stops == -3...7)
    }

    @Test func aDialledWeightKeepsAFineStepAndLeadsTheNextSets() {
        var w = Lab.workout([Lab.set(60), Lab.set(60), Lab.set(60)])
        w.dialWeight(Lab.at(0, 0), to: 60.125, unit: .kg)
        #expect(w.column(0, \.weightKg) == [60.125, 60.125, 60.125])
        #expect(w.column(0, \.edited) == [true, false, false])
        w.dialWeight(Lab.at(0, 0), to: 900, unit: .kg)
        #expect(w.blocks[0].sets[0].weightKg == 500)
        let before = w
        w.dialWeight(Lab.at(0, 0), to: .nan, unit: .kg)
        w.dialWeight(Lab.at(0, 9), to: 20, unit: .kg)
        #expect(w == before)
    }

    @Test func aDialledWeightInPoundsIsKeptAsShown() {
        var w = Lab.workout([Lab.set(0)])
        w.dialWeight(Lab.at(0, 0), to: 135, unit: .lb)
        #expect(w.blocks[0].sets[0].entered == EnteredWeight(value: 135, unit: .lb))
        #expect(w.blocks[0].sets[0].shown(in: .lb) == 135)
        #expect(w.weightStep(Lab.at(0, 0), unit: .lb, facts: facts) == 5)
        #expect(w.weightStep(Lab.at(4, 0), unit: .lb, facts: facts) == nil)
    }

    @Test func anEarlierSetIsCopiedExactly() {
        var w = Lab.workout([Lab.set(0), Lab.set(0)])
        w.dialWeight(Lab.at(0, 0), to: 135, unit: .lb)
        w.copy(SetFact(weightKg: 60, reps: 7), to: Lab.at(0, 0))
        for set in w.blocks[0].sets {
            #expect(set.weightKg == 60)
            #expect(set.reps == 7)
            #expect(set.entered == nil)
        }
        w.tick(Lab.at(0, 0), facts: facts, today: Lab.today, now: Lab.now)
        let before = w
        w.copy(SetFact(weightKg: 80, reps: 3), to: Lab.at(0, 0))
        #expect(w == before)
    }

    @Test func aLoggedSetIgnoresTheDial() {
        var w = Lab.workout([Lab.set(60), Lab.set(60)])
        w.tick(Lab.at(0, 0), facts: facts, today: Lab.today, now: Lab.now)
        let before = w
        w.dialWeight(Lab.at(0, 0), to: 80, unit: .kg)
        #expect(w == before)
    }

    @Test func aSlideLogsPastTheMarkOrWithAFlick() {
        #expect(SlideToLog.logs(moved: 180, speed: 0, length: 300))
        #expect(!SlideToLog.logs(moved: 170, speed: 0, length: 300))
        #expect(SlideToLog.logs(moved: 90, speed: 900, length: 300))
        #expect(!SlideToLog.logs(moved: 30, speed: 3000, length: 300))
        #expect(!SlideToLog.logs(moved: 290, speed: -400, length: 300))
        #expect(!SlideToLog.logs(moved: 10, speed: 0, length: 0))
    }

    @Test func aRestSlideMovesInFives() {
        #expect(RestSlide.seconds(moved: 11, left: 60) == 0)
        #expect(RestSlide.seconds(moved: 38, left: 60) == 15)
        #expect(RestSlide.seconds(moved: -38, left: 60) == -15)
        #expect(RestSlide.seconds(moved: -900, left: 41.4) == -42)
        #expect(RestSlide.seconds(moved: 5000, left: 60) == 540)
        #expect(RestSlide.seconds(moved: .nan, left: 60) == 0)
    }
}
