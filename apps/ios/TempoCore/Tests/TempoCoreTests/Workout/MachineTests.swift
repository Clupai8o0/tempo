import Foundation
import Testing
@testable import TempoCore

@Suite("Machine settings")
struct MachineTests {
    @Test func settingsAreCleanedAndBounded() throws {
        let machine = try #require(Machine(unit: .kg, weights: [.nan, .infinity, -5, 0, 0.001, 5.004, 5, 10.126, 500, 501]))
        #expect(machine.weights == [5, 10.13, 500])
        #expect(Machine(unit: .kg, weights: [0, 5, 5.001, 501]) == nil)
        let many = try #require(Machine(unit: .kg, weights: (1...100).map(Double.init)))
        #expect(many.weights.count == 80)
        let pounds = try #require(Machine(unit: .lb, weights: [10, 1000, 1100, 1200]))
        #expect(pounds.weights == [10, 1000, 1100])
    }

    @Test func aHandEnteredRangeKeepsItsLastWeight() throws {
        let machine = try #require(Machine(unit: .kg, lowest: 5, highest: 22, step: 5))
        #expect(machine.weights == [5, 10, 15, 20, 22])
        #expect(machine.evenStep == nil)
        #expect(machine.stepKg == 5)
        #expect(Machine(unit: .kg, lowest: 5, highest: 20, step: 5)?.evenStep == 5)
        #expect(Machine(unit: .kg, lowest: 5, highest: 20, step: 0) == nil)
        #expect(Machine(unit: .kg, lowest: 20, highest: 5, step: 5) == nil)
        #expect(Machine(unit: .kg, lowest: 5, highest: .infinity, step: 5) == nil)
        let many = try #require(Machine(unit: .kg, lowest: 1, highest: 500, step: 1))
        #expect(many.weights.count == 80)
        #expect(many.weights.last == 500)
    }

    @Test func addOnsInterleaveAndUseTheMedianGap() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 10, 20], addOn: 2.5))
        #expect(machine.stops == [5, 7.5, 10, 12.5, 20, 22.5])
        #expect(machine.stepKg == 2.5)
        #expect(machine.evenStep == nil)
        #expect(Machine(unit: .kg, weights: [5, 10, 20], addOn: 5)?.stops == [5, 10, 15, 20, 25])
        for addOn in [0, 0.001, -1, .nan, .infinity, 10, 15] {
            #expect(Machine(unit: .kg, weights: [5, 10, 20], addOn: addOn)?.addOn == nil)
        }
        #expect(Machine(unit: .kg, weights: [5, 10, 20], addOn: 0.125)?.stops == [5, 5.125, 10, 10.125, 20, 20.125])
        #expect(Machine(unit: .kg, weights: [5, 10, 20, 30])?.stepKg == 10)
        #expect(Machine(unit: .kg, weights: [495, 500], addOn: 2.5)?.stops == [495, 497.5, 500])
    }

    @Test func nearestHoldsAtTheEndsAndBreaksTiesDownward() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 10, 20]))
        #expect(machine.nearest(toKg: 0) == 5)
        #expect(machine.nearest(toKg: 1000) == 20)
        #expect(machine.nearest(toKg: 7.5) == 5)
        #expect(Machine(unit: .kg, weights: [3.9, 4.1])?.nearest(toKg: 4) == 3.9)
        #expect(machine.nearest(toKg: 15) == 10)
        #expect(machine.nearest(toKg: .greatestFiniteMagnitude) == 20)
    }

    @Test func steppingFromBetweenSettingsUsesTheDirection() throws {
        let machine = try #require(Machine(unit: .kg, weights: [5, 10, 20]))
        #expect(machine.stop(fromKg: 12, by: 1) == 20)
        #expect(machine.stop(fromKg: 12, by: -1) == 10)
        #expect(machine.stop(fromKg: 12, by: -2) == 5)
        #expect(machine.stop(fromKg: 1, by: 1) == 5)
        #expect(machine.stop(fromKg: 30, by: -1) == 20)
        #expect(machine.stop(fromKg: 5, by: -1) == 5)
        #expect(machine.stop(fromKg: 20, by: 1) == 20)
        #expect(machine.stop(fromKg: 10.001, by: 1) == 20)
        #expect(machine.stop(fromKg: 10, by: Int.max) == 20)
        #expect(machine.stop(fromKg: 10, by: Int.min) == 5)
    }

    @Test(arguments: [WeightUnit.kg, .lb])
    func displayedStopsMatchStoredSets(personUnit: WeightUnit) throws {
        for printedUnit in WeightUnit.allCases {
            let machine = try #require(Machine(unit: printedUnit, weights: [5, 10.13, 15.25], addOn: 1.1))
            let expected = machine.stops.map { stop in
                DraftSet(id: "s", weightKg: machine.kg(stop), reps: 5, entered: machine.entered(stop)).shown(in: personUnit)
            }
            #expect(machine.shown(in: personUnit) == Array(Set(expected)).sorted())
            #expect(machine.entered(10.13) == nil)
        }
        // A stop weighs the same as that number typed by hand, so neither can pass for a record over the other.
        #expect(Machine(unit: .lb, weights: [50, 60])?.kg(60) == EnteredWeight(value: 60, unit: .lb).kg)
        let fine = try #require(Machine(unit: .kg, weights: [5, 5.01, 5.02]))
        #expect(fine.shown(in: .lb).count == 1)
    }

    @Test func decodingAlsoCleansSettings() throws {
        let data = Data(#"{"unit":"kg","weights":[10,5,5,0],"addOn":20}"#.utf8)
        let machine = try JSONDecoder().decode(Machine.self, from: data)
        #expect(machine.weights == [5, 10])
        #expect(machine.addOn == nil)
        #expect(try JSONDecoder().decode(Machine.self, from: JSONEncoder().encode(machine)) == machine)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Machine.self, from: Data(#"{"unit":"kg","weights":[5]}"#.utf8))
        }
    }
}
