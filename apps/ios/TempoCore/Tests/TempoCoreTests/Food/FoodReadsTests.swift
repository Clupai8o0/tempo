import Foundation
import Testing
@testable import TempoCore

/// The bodies and replies of `POST /api/food/read-meal` and `/read-scale`, as `apps/api/app/schemas/food.py` writes them.
@Suite("Food reads")
struct FoodReadsTests {
    private static let meal = Data("""
    {"is_food": true, "title": "Chicken burrito bowl", "estimate_kcal": 640,
     "items": [{"name": "Rice", "kcal": 260}, {"name": "Chicken", "kcal": 380}],
     "questions": [{"id": "q1", "text": "Cooked in oil?", "default_index": 0,
                    "options": [{"label": "As pictured", "kcal_delta": 0}, {"label": "Lots", "kcal_delta": 120}]}]}
    """.utf8)

    private func fields(_ body: Data) throws -> [String: String] {
        try JSONDecoder().decode([String: String].self, from: body)
    }

    @Test("A photo goes with its type, and a note only when there is one")
    func bodies() throws {
        let jpeg = Data([0xFF, 0xD8, 0xFF])
        #expect(try fields(FoodReads.body(jpeg: jpeg, note: "  ")) == ["image_base64": "/9j/", "media_type": "image/jpeg"])
        #expect(try fields(FoodReads.body(jpeg: nil, note: " two eggs \n")) == ["note": "two eggs"])
        let long = try fields(FoodReads.body(jpeg: nil, note: String(repeating: "é", count: 900)))
        #expect(long["note"]?.unicodeScalars.count == FoodReads.noteLimit)
    }

    @Test("A reply becomes a draft that adds up")
    func reply() throws {
        let draft = try FoodReads.meal(status: 200, data: Self.meal)
        #expect(draft.title == "Chicken burrito bowl")
        #expect(try Breakdown(draft: draft, choices: [0]).totalKcal == 640)
        #expect(try Breakdown(draft: draft, choices: [1]).totalKcal == 760)
    }

    @Test("A question with no usual answer is a failed read")
    func brokenQuestion() {
        let text = String(decoding: Self.meal, as: UTF8.self).replacingOccurrences(of: "\"default_index\": 0", with: "\"default_index\": 5")
        #expect(throws: ReadProblem.unavailable) {
            try FoodReads.meal(status: 200, data: Data(text.utf8))
        }
    }

    @Test("Each failure says what the person can do about it", arguments: [
        (401, ReadProblem.signedOut), (403, .signedOut), (429, .limit), (503, .unavailable), (500, .unavailable),
        (422, .rejected("The photo must be 3 MB or smaller.")),
    ])
    func failures(status: Int, problem: ReadProblem) {
        let data = Data(#"{"error": {"kind": "validation", "message": "The photo must be 3 MB or smaller."}}"#.utf8)
        #expect(throws: problem) {
            try FoodReads.meal(status: status, data: data)
        }
    }

    @Test("A page that is not ours is a failed read, not a crash")
    func notJson() {
        #expect(throws: ReadProblem.unavailable) {
            try FoodReads.meal(status: 200, data: Data("<html>".utf8))
        }
        #expect(throws: ReadProblem.unavailable) {
            try FoodReads.weight(status: 422, data: Data("<html>".utf8))
        }
    }

    @Test("A scale that was not clear, or shows no body weight, gives no number")
    func scale() throws {
        #expect(try FoodReads.weight(status: 200, data: Data(#"{"kg": 78.2, "shown_as": "172.4 lb"}"#.utf8)) == WeightReading(kg: 78.2, shownAs: "172.4 lb"))
        #expect(try FoodReads.weight(status: 200, data: Data(#"{"kg": null, "shown_as": null}"#.utf8)).kg == nil)
        #expect(try FoodReads.weight(status: 200, data: Data(#"{"kg": 4.1, "shown_as": "4.1 kg"}"#.utf8)).kg == nil)
    }
}
