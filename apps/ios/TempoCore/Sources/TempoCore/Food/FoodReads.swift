import Foundation

/// A weight read off a photo of a scale; `kg` is nil when the display was not clear.
public struct WeightReading: Codable, Sendable, Hashable {
    public var kg: Double?
    /// The display as it was read, such as "172.4 lb".
    public var shownAs: String?

    enum CodingKeys: String, CodingKey {
        case kg, shownAs = "shown_as"
    }

    public init(kg: Double?, shownAs: String?) {
        self.kg = kg
        self.shownAs = shownAs
    }
}

/// Why a photo or a description was not read.
public enum ReadProblem: Error, Sendable, Hashable {
    /// Reads need an account.
    case signedOut
    /// Today's reads are used up.
    case limit
    case offline
    /// The server turned the photo or note down, with a sentence for the person.
    case rejected(String)
    /// Anything that may work on a second try.
    case unavailable
}

/// What goes to the server to have a meal or a scale read, and what comes back (docs/23).
/// Only the photo or note itself is sent. This file does no networking.
public enum FoodReads {
    /// The longest note the server takes.
    public static let noteLimit = 500

    /// The request body: a JPEG, a note, or both.
    public static func body(jpeg: Data?, note: String? = nil) throws -> Data {
        var out: [String: String] = [:]
        if let jpeg {
            out["image_base64"] = jpeg.base64EncodedString()
            out["media_type"] = "image/jpeg"
        }
        let clean = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !clean.isEmpty {
            out["note"] = String(String.UnicodeScalarView(clean.unicodeScalars.prefix(noteLimit)))
        }
        return try JSONEncoder().encode(out)
    }

    /// The meal in a reply. A question whose usual answer is missing would break the sum, so it counts as a failed read.
    public static func meal(status: Int, data: Data) throws -> MealDraft {
        let draft = try decode(MealDraft.self, status: status, data: data)
        guard draft.questions.allSatisfy({ $0.options.indices.contains($0.defaultIndex) }) else {
            throw ReadProblem.unavailable
        }
        return draft
    }

    /// The weight in a reply; one outside what a person can weigh counts as not clear.
    public static func weight(status: Int, data: Data) throws -> WeightReading {
        var reading = try decode(WeightReading.self, status: status, data: data)
        if let kg = reading.kg, !WeighIns.validKg.contains(kg) {
            reading.kg = nil
        }
        return reading
    }

    private struct Failure: Decodable {
        struct Detail: Decodable {
            let message: String
        }
        let error: Detail
    }

    private static func decode<Value: Decodable>(_ type: Value.Type, status: Int, data: Data) throws -> Value {
        switch status {
        case 200:
            guard let value = try? JSONDecoder().decode(type, from: data) else {
                throw ReadProblem.unavailable
            }
            return value
        case 401, 403:
            throw ReadProblem.signedOut
        case 429:
            throw ReadProblem.limit
        case 422:
            guard let failure = try? JSONDecoder().decode(Failure.self, from: data) else {
                throw ReadProblem.unavailable
            }
            throw ReadProblem.rejected(failure.error.message)
        default:
            throw ReadProblem.unavailable
        }
    }
}
