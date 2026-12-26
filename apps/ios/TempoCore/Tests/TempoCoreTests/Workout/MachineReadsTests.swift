import Foundation
import Testing
@testable import TempoCore

@Suite("Machine photo reads")
struct MachineReadsTests {
    private func reply(kind: String = "stack", unit: String = "\"lb\"", weights: String = "[10, 20, 30]", sure: Bool = true) -> Data {
        Data("{\"kind\":\"\(kind)\",\"unit\":\(unit),\"weights\":\(weights),\"add_on\":2.5,\"sure\":\(sure)}".utf8)
    }

    @Test func photoBodyIncludesThePreferredUnit() throws {
        let fields = try JSONDecoder().decode([String: String].self, from: MachineReads.body(jpeg: Data([255, 216, 255]), preferUnit: .kg))
        #expect(fields == ["image_base64": "/9j/", "media_type": "image/jpeg", "prefer_unit": "kg"])
    }

    @Test func printedUnitWinsAndUnprintedUnitFallsBack() throws {
        let reading = try MachineReads.reading(status: 200, data: reply())
        #expect(reading.kind == .stack)
        #expect(reading.sure)
        #expect(reading.machine(unit: .kg)?.unit == .lb)
        #expect(reading.machine(unit: .kg)?.addOn == 2.5)
        let unprinted = try MachineReads.reading(status: 200, data: reply(kind: "dumbbells", unit: "null", sure: false))
        #expect(unprinted.machine(unit: .kg)?.unit == .kg)
        #expect(unprinted.machine(unit: .lb)?.unit == .lb)
    }

    @Test(arguments: ["unmarked", "plates", "none", "future"])
    func unsupportedKindsGiveNoMachine(kind: String) throws {
        let reading = try MachineReads.reading(status: 200, data: reply(kind: kind))
        #expect(reading.machine(unit: .kg) == nil)
        if kind == "future" {
            #expect(reading.kind == .none)
        }
    }

    @Test func tooFewCleanSettingsGiveNoMachine() throws {
        let reading = try MachineReads.reading(status: 200, data: reply(weights: "[0, -1, 10, 10, 2000]"))
        #expect(reading.machine(unit: .kg) == nil)
    }

    @Test(arguments: [(401, ReadProblem.signedOut), (403, .signedOut), (429, .limit), (503, .unavailable), (422, .rejected("Try again."))])
    func failuresUseSharedDecoding(status: Int, problem: ReadProblem) {
        #expect(throws: problem) {
            try MachineReads.reading(status: status, data: Data(#"{"error":{"message":"Try again."}}"#.utf8))
        }
    }

    @Test func damagedRepliesAreUnavailable() {
        for status in [200, 422] {
            #expect(throws: ReadProblem.unavailable) {
                try MachineReads.reading(status: status, data: Data("<html>".utf8))
            }
        }
    }
}
