import Foundation
import Testing
@testable import TempoCore

@Suite("Machine workout weights")
struct MachineWorkoutTests {
    private func facts(_ machine: Machine, bump: Double? = nil) -> [String: MoveFacts] {
        ["squat": MoveFacts(move: Lab.traits("squat"), lastSets: [SetFact(weightKg: machine.kg(20), reps: 5)], bumpKg: bump, machine: machine)]
    }

    @Test(arguments: [WeightUnit.kg, .lb])
    func steppersAndDialUseThePrintedStops(personUnit: WeightUnit) throws {
        for printedUnit in WeightUnit.allCases {
            let machine = try #require(Machine(unit: printedUnit, weights: [10, 20, 35], addOn: 2.5))
            let facts = facts(machine)
            var workout = Lab.workout([Lab.set(machine.kg(20)), Lab.set(machine.kg(20))])
            workout.adjustWeight(Lab.at(0, 0), by: 1, unit: personUnit, facts: facts)
            #expect(abs(workout.blocks[0].sets[0].weightKg - machine.kg(22.5)) < 0.001_001)
            workout.adjustWeight(Lab.at(0, 0), by: -2, unit: personUnit, facts: facts)
            #expect(abs(workout.blocks[0].sets[0].weightKg - machine.kg(12.5)) < 0.001_001)
            workout.dialWeight(Lab.at(0, 0), to: machine.shown(35, in: personUnit), unit: personUnit, facts: facts)
            for set in workout.blocks[0].sets {
                #expect(abs(set.weightKg - machine.kg(35)) < 0.001_001)
                #expect(set.entered == (printedUnit == .lb ? EnteredWeight(value: 35, unit: .lb) : nil))
                #expect(machine.shown(in: personUnit).contains(set.shown(in: personUnit)))
            }
            #expect(workout.blocks[0].sets.map(\.edited) == [true, false])
        }
    }

    @Test func aFractionalPoundStopKeepsItsExactKilograms() throws {
        let machine = try #require(Machine(unit: .lb, weights: [10.13, 20.13, 30.13]))
        let facts = facts(machine)
        for unit in WeightUnit.allCases {
            var workout = Lab.workout([Lab.set(0)])
            workout.dialWeight(Lab.at(0, 0), to: machine.shown(20.13, in: unit), unit: unit, facts: facts)
            let set = workout.blocks[0].sets[0]
            #expect(abs(set.weightKg - machine.kg(20.13)) < 0.001_001)
            #expect(set.entered == nil)
            #expect(machine.shown(in: unit).contains(set.shown(in: unit)))
        }
    }

    @Test func aDialCanSelectCloseDistinctMachineValues() throws {
        let machine = try #require(Machine(unit: .lb, weights: [5, 10], addOn: 0.001))
        var workout = Lab.workout([Lab.set(machine.kg(5))])
        let target = machine.shown(5.001, in: .kg)
        workout.dialWeight(Lab.at(0, 0), to: target, unit: .kg, facts: facts(machine))
        #expect(workout.blocks[0].sets[0].shown(in: .kg) == target)
        let close = try #require(Machine(unit: .kg, weights: [5, 10], addOn: 0.0004))
        workout = Lab.workout([Lab.set(5)])
        workout.dialWeight(Lab.at(0, 0), to: 5.0003, unit: .kg, facts: facts(close))
        #expect(workout.blocks[0].sets[0].shown(in: .kg) == close.shown(5.0004, in: .kg))
    }

    @Test func typedLiveWeightsWinUntilThePersonStepsThem() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        let facts = facts(machine)
        var workout = Lab.workout([Lab.set(10), Lab.set(10), Lab.set(10)])
        workout.setWeight(Lab.at(0, 0), typed: 15, unit: .kg)
        workout.fit("squat", facts: facts)
        #expect(workout.column(0, \.weightKg).allSatisfy { abs($0 - 15) < 0.001_001 })
        workout.adjustWeight(Lab.at(0, 0), by: 1, unit: .lb, facts: facts)
        #expect(abs(workout.blocks[0].sets[0].weightKg - 20) < 0.001_001)
        workout.setWeight(Lab.at(0, 0), typed: 15, unit: .kg)
        workout.adjustWeight(Lab.at(0, 0), by: -1, unit: .kg, facts: facts)
        #expect(abs(workout.blocks[0].sets[0].weightKg - 10) < 0.001_001)
    }

    @Test func copiedHandEntriesSurviveRemovingTheirSourceAndReloading() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        let facts = facts(machine)
        var workout = Lab.workout([Lab.set(10), Lab.set(10), Lab.set(10)])
        workout.setWeight(Lab.at(0, 0), typed: 15, unit: .kg)
        workout.removeSet(Lab.at(0, 0), facts: facts)
        workout = try JSONDecoder().decode(OpenWorkout.self, from: JSONEncoder().encode(workout))
        workout.addSet(block: 0, newId: { "added" })
        workout.fit("squat", facts: facts)
        #expect(workout.column(0, \.weightKg).allSatisfy { abs($0 - 15) < 0.001_001 })
        #expect(workout.column(0, \.edited) == [false, false, false])
    }

    @Test func oldDraftsRecoverTheirCopiedHandEntries() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        let facts = facts(machine)
        var workout = Lab.workout([Lab.set(10), Lab.set(10), Lab.set(10)])
        workout.setWeight(Lab.at(0, 0), typed: 15, unit: .kg)
        let saved = try JSONEncoder().encode(workout)
        var object = try #require(try JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var blocks = try #require(object["blocks"] as? [[String: Any]])
        for block in blocks.indices {
            var sets = try #require(blocks[block]["sets"] as? [[String: Any]])
            for set in sets.indices {
                sets[set].removeValue(forKey: "followsHand")
            }
            blocks[block]["sets"] = sets
        }
        object["blocks"] = blocks
        workout = try JSONDecoder().decode(OpenWorkout.self, from: JSONSerialization.data(withJSONObject: object))
        workout.fit("squat", facts: facts)
        workout.removeSet(Lab.at(0, 0), facts: facts)
        workout.fit("squat", facts: facts)
        #expect(workout.column(0, \.weightKg).allSatisfy { abs($0 - 15) < 0.001_001 })
        #expect(workout.column(0, \.edited) == [false, false])
    }

    @Test func steppingFartherOutsideTheStackKeepsATypedWeight() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 10, 20]))
        let facts = facts(machine)
        for (weight, away) in [(0.0, -1), (2.0, -1), (30.0, 1)] {
            var workout = Lab.workout([Lab.set(weight)])
            let before = workout
            workout.adjustWeight(Lab.at(0, 0), by: away, unit: .kg, facts: facts)
            #expect(workout == before)
            workout.adjustWeight(Lab.at(0, 0), by: -away, unit: .kg, facts: facts)
            let expected = away < 0 ? 5.0 : 20.0
            #expect(abs(workout.blocks[0].sets[0].weightKg - expected) < 0.001_001)
        }
    }

    @Test func fittingChangesOnlyUntouchedOpenPositiveWeights() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        let facts = facts(machine)
        var workout = Lab.workout([
            Lab.set(1), Lab.set(90), Lab.set(15), Lab.set(15, edited: true), Lab.set(15, done: 1), Lab.set(15), Lab.set(0),
        ])
        workout.hold = HoldTimer(block: 0, set: 5, targetSeconds: 30, startedAt: Lab.now)
        workout.blocks.append(WorkoutBlock(id: "other", exercise: "bench", sets: [Lab.set(15)]))
        workout.fit("squat", facts: facts)
        #expect(workout.column(0, \.weightKg) == [10, 30, 10, 15, 15, 15, 0])
        #expect(workout.column(0, \.edited) == [false, false, false, true, false, false, false])
        #expect(workout.blocks[1].sets[0].weightKg == 15)
        let before = workout
        workout.adjustWeight(Lab.at(0, 4), by: 1, unit: .kg, facts: facts)
        workout.adjustWeight(Lab.at(0, 5), by: 1, unit: .kg, facts: facts)
        workout.dialWeight(Lab.at(0, 4), to: 20, unit: .kg, facts: facts)
        workout.dialWeight(Lab.at(0, 5), to: 20, unit: .kg, facts: facts)
        #expect(workout == before)
    }

    @Test func aSmallBumpReachesTheNextSetting() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 15, 20, 25, 30]))
        let facts = facts(machine, bump: 2.5)
        let workout = Lab.start(facts: facts)
        #expect(workout.column(0, \.weightKg) == [25, 25, 25])
        #expect(workout.column(0, \.edited) == [false, false, false])
        var open = Lab.workout([Lab.set(22.5)])
        open.fit("squat", facts: facts)
        #expect(open.column(0, \.weightKg) == [25])
        var quiet = Lab.workout([Lab.set(22.5)])
        quiet.quiet = true
        quiet.fit("squat", facts: facts)
        #expect(quiet.column(0, \.weightKg) == [20])
        #expect(Lab.start(facts: facts, quiet: true).column(0, \.weightKg) == [15, 15, 15])
    }

    @Test func aStartingBumpNeverSkipsASetting() throws {
        // The usual gap is 10, but the next weight after 5 is 10.
        let odd = try #require(Machine(unit: .kg, weights: [5, 10, 15, 25, 35, 45, 55]))
        var facts = facts(odd, bump: odd.stepKg)
        facts["squat"]?.lastSets = [SetFact(weightKg: 5, reps: 5)]
        #expect(Lab.start(facts: facts).column(0, \.weightKg) == [10, 10, 10])
        let shown = try #require(facts["squat"]).prefill(PlannedSets(sets: 3), quiet: false)
        #expect(shown.map(\.weightKg) == [10, 10, 10])
    }

    @Test func anEasyDayIsLighterOnEveryStack() throws {
        let machine = try #require(Machine(unit: .kg, lowest: 7, highest: 91, step: 7))
        for last in stride(from: 14.0, through: 91, by: 7) {
            var fact = try #require(facts(machine, bump: 7)["squat"])
            fact.lastSets = [SetFact(weightKg: last, reps: 5)]
            let eased = try #require(fact.prefill(PlannedSets(sets: 1), quiet: true).first)
            #expect(eased.weightKg < last)
            // Assisted: more help is the easier side.
            fact.move.assisted = true
            fact.bumpKg = nil
            let helped = try #require(fact.prefill(PlannedSets(sets: 1), quiet: true).first)
            #expect(last == 91 ? helped.weightKg == 91 : helped.weightKg > last)
        }
    }

    @Test func typingTheSameNumberKeepsItWhenAMachineArrives() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        var workout = Lab.workout([Lab.set(15), Lab.set(15)])
        workout.setWeight(Lab.at(0, 0), typed: 15, unit: .kg)
        workout.fit("squat", facts: facts(machine))
        #expect(workout.column(0, \.weightKg) == [15, 10])
    }

    @Test func aBumpIsOneWeightUpHoweverTheGapsFall() throws {
        // Last time 20, and the usual step had already carried the set past 21.
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 21, 30]))
        let facts = facts(machine, bump: 2.5)
        var open = Lab.workout([Lab.set(22.5)])
        open.fit("squat", facts: facts)
        #expect(open.column(0, \.weightKg) == [21])
        let once = open
        open.fit("squat", facts: facts)
        #expect(open == once)
    }

    @Test func propagatingAStepSkipsAHeldDestination() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 20, 30]))
        let facts = facts(machine)
        var workout = Lab.workout([Lab.set(10), Lab.set(10), Lab.set(10)])
        workout.hold = HoldTimer(block: 0, set: 1, targetSeconds: 30, startedAt: Lab.now)
        let held = workout.blocks[0].sets[1]
        workout.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
        #expect(workout.blocks[0].sets[1] == held)
        #expect(workout.column(0, \.weightKg) == [20, 10, 20])
    }

    @Test func aSmallAddOnDoesNotStallTheStepper() throws {
        for unit in WeightUnit.allCases {
            for addOn in [0.05, 0.125] {
                let machine = try #require(Machine(unit: unit, weights: [5, 10], addOn: addOn))
                let facts = facts(machine)
                var workout = Lab.workout([Lab.set(machine.kg(5))])
                workout.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
                #expect(abs(workout.blocks[0].sets[0].weightKg - machine.kg(5 + addOn)) < 0.001_001)
                workout.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
                #expect(abs(workout.blocks[0].sets[0].weightKg - machine.kg(10)) < 0.001_001)
                workout.adjustWeight(Lab.at(0, 0), by: -1, unit: .kg, facts: facts)
                #expect(abs(workout.blocks[0].sets[0].weightKg - machine.kg(5 + addOn)) < 0.001_001)
                #expect(machine.stepKg > 0)
            }
        }
    }

    @Test func conversionRoundingDoesNotStepInTheWrongDirection() throws {
        let machine = try #require(Machine(unit: .lb, weights: [5, 11.02]))
        var workout = Lab.workout([Lab.set(5)])
        let before = workout
        workout.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts(machine))
        #expect(workout == before)
    }

    @Test func choosingAStopNormalizesStoredConversionRounding() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 10]))
        var workout = Lab.workout([Lab.set(5.001)])
        workout.dialWeight(Lab.at(0, 0), to: 5, unit: .kg, facts: facts(machine))
        #expect(workout.blocks[0].sets[0].shown(in: .kg) == 5)
        #expect(workout.blocks[0].sets[0].edited)
    }

    @Test func closeSettingsKeepTheirOwnPlacesInPoundDisplays() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 7.51], addOn: 2.49))
        let facts = facts(machine)
        var workout = Lab.workout([Lab.set(7.51)])
        let shown = workout.blocks[0].sets[0].shown(in: .lb)
        let before = workout
        workout.dialWeight(Lab.at(0, 0), to: shown, unit: .lb, facts: facts)
        #expect(workout == before)
        workout.adjustWeight(Lab.at(0, 0), by: -1, unit: .lb, facts: facts)
        #expect(workout.blocks[0].sets[0].weightKg == 7.49)
    }

    @Test func startAddAndSwapAllFitAndPlanEntriesFollowTheSetting() throws {
        for printedUnit in WeightUnit.allCases {
            let machine = try #require(Machine(unit: printedUnit, weights: [10, 20, 35]))
            let facts = facts(machine)
            let planEntry = EnteredWeight(value: 16, unit: printedUnit)
            let workout = Lab.start([Lab.line("squat", kg: planEntry.kg, entered: planEntry)], facts: facts)
            for set in workout.blocks[0].sets {
                #expect(abs(set.weightKg - machine.kg(20)) < 0.001_001)
                #expect(set.entered == machine.entered(20))
                #expect(!set.edited)
            }
            var added = Lab.workout([Lab.set(50)], exercise: "bench")
            let ids = Lab.Ids()
            added.addMove("squat", sets: 2, facts: facts, newId: ids.next)
            #expect(added.column(1, \.weightKg).allSatisfy { abs($0 - machine.kg(20)) < 0.001_001 })
            added.swap(block: 0, to: "squat", facts: facts, newId: ids.next)
            #expect(added.column(0, \.weightKg).allSatisfy { abs($0 - machine.kg(20)) < 0.001_001 })
        }
    }

    @Test func machineStepsOverrideCustomStepsForNextTime() throws {
        let machine = try #require(Machine(unit: .kg, weights: [10, 15, 20]))
        var facts = facts(machine)
        facts["squat"]?.weightStepKg = 1
        let workout = Lab.workout([Lab.set(15, rpe: 7, done: 1)])
        #expect(workout.nextTime(feel: nil, facts: facts).first?.kg == 5)
        #expect(facts["squat"]?.stepKg == 5)
        #expect(workout.weightStep(Lab.at(0, 0), unit: .kg, facts: facts) == 5)
        #expect(MovePref(weightStepKg: 1, machine: machine).stepKg == 5)
        #expect(MovePref(weightStepKg: 1).stepKg == 1)
    }

    @Test func explicitDialsIncludeStartAndWriteEverySetting() {
        let scale = DialScale(start: 12, values: [20, 5, 10, 5, .nan])
        #expect(scale.stops == -2...1)
        #expect(scale.stops.map(scale.value) == [5, 10, 12, 20])
        #expect(scale.stop(for: 12) == 0)
        #expect(scale.stop(for: 5) == -2)
        #expect(scale.stop(for: 20) == 1)
        #expect(scale.stop(for: 15) == nil)
        #expect(scale.stops.allSatisfy(scale.isWritten))
        #expect(scale.value(at: Int.min) == 5)
        #expect(scale.value(at: Int.max) == 20)
        let close = DialScale(start: 10.0004, values: [5, 10, 20])
        #expect(close.stops.map(close.value) == [5, 10.0004, 20])
        let fine = DialScale(start: 0, values: [5, 5.0004])
        #expect(fine.stop(for: 5.0004) == 2)
        let fineAtStart = DialScale(start: 5, values: [5, 5.0004])
        #expect(fineAtStart.stops == 0...1)
        #expect(fineAtStart.value(at: 1) == 5.0004)
        let between = DialScale(start: 5.0002, values: [5, 5.0004, 10])
        #expect(between.stops.count == 3)
        #expect(between.value(at: 0) == 5.0002)
        let near = DialScale(start: 5.0003, values: [5, 5.0004, 10])
        #expect(near.stop(for: 5.0004) == 0)
        #expect(DialScale(start: 12, values: []).stops == 0...0)
    }

    @Test func aRetypedNumberIsNotWrittenOverByTheSetBefore() throws {
        let facts = Lab.facts()
        var w = Lab.start([Lab.line("squat", 3)])
        let (kg, reps) = (w.blocks[0].sets[1].weightKg, w.blocks[0].sets[1].reps)
        w.setWeight(Lab.at(0, 1), typed: kg, unit: .kg)
        w.adjustWeight(Lab.at(0, 0), by: 1, unit: .kg, facts: facts)
        #expect(w.blocks[0].sets.map(\.weightKg) == [kg + 2.5, kg, kg])
        w = Lab.start([Lab.line("squat", 3)])
        w.setReps(Lab.at(0, 1), reps, facts: facts)
        w.adjustReps(Lab.at(0, 0), by: 1, facts: facts)
        #expect(w.blocks[0].sets.map(\.reps) == [reps + 1, reps, reps])
    }

    @Test func pastSetsAndPlansStepAlongTheMachine() throws {
        let machine = try #require(Machine(unit: .lb, weights: [10, 20, 35]))
        let up = try #require(machine.stepped(fromKg: machine.kg(20), by: 1))
        #expect(up.kg == machine.kg(35) && up.entered == EnteredWeight(value: 35, unit: .lb))
        #expect(machine.stepped(fromKg: machine.kg(35), by: 1)?.kg == machine.kg(35))
        #expect(machine.stepped(fromKg: machine.kg(35) + 5, by: 1) == nil)
        #expect(machine.stepped(fromKg: machine.kg(35) + 5, by: -1)?.kg == machine.kg(35))
    }
}
