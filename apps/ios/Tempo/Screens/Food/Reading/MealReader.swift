#if FOOD_AI
import Foundation
import TempoCore

/// Something that can turn a photo or a few words into calories, a scale into a weight, or a gym machine into its weights.
/// Reading needs the server, so all of it stays out of builds without `FOOD_AI` (see `project.yml`).
protocol MealReading: Sendable {
    func meal(jpeg: Data?, note: String?) async throws -> MealDraft
    func weight(jpeg: Data) async throws -> WeightReading
    /// `unit` is the one wanted when the machine is marked in both.
    func machine(jpeg: Data, unit: WeightUnit) async throws -> MachineReading
}

enum MealReader {
    static var current: any MealReading {
        #if DEBUG
        if Demo.name != nil {
            return DemoReader()
        }
        #endif
        return ServerReader(token: nil)
    }
}

/// The yes to sending photos and descriptions, kept on this phone. Nothing is sent without it.
enum ReadConsent {
    static let key = "food-reads-allowed"
}

/// The API's three reads. `token` stays nil until people can sign in, and then nothing is sent at all.
struct ServerReader: MealReading {
    var base = URL(string: "https://api.tempo.clupai.com/api/")!
    let token: String?

    func meal(jpeg: Data?, note: String?) async throws -> MealDraft {
        let (status, data) = try await post("food/read-meal", FoodReads.body(jpeg: jpeg, note: note))
        return try FoodReads.meal(status: status, data: data)
    }

    func weight(jpeg: Data) async throws -> WeightReading {
        let (status, data) = try await post("food/read-scale", FoodReads.body(jpeg: jpeg))
        return try FoodReads.weight(status: status, data: data)
    }

    func machine(jpeg: Data, unit: WeightUnit) async throws -> MachineReading {
        let (status, data) = try await post("machines/read", MachineReads.body(jpeg: jpeg, preferUnit: unit))
        return try MachineReads.reading(status: status, data: data)
    }

    private func post(_ path: String, _ body: Data) async throws -> (Int, Data) {
        guard let token else {
            throw ReadProblem.signedOut
        }
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        // The server gives up on the model after 55 seconds.
        request.timeoutInterval = 65
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
        } catch let error as URLError where error.code != .cancelled {
            throw error.code == .timedOut ? ReadProblem.unavailable : ReadProblem.offline
        }
    }
}

extension ReadProblem {
    var words: String {
        switch self {
        case .signedOut:
            return "Reading photos needs an account, and signing in is not here yet. Type it in for now."
        case .limit:
            return "That is all the reads for today. Typing still works."
        case .offline:
            return "You look offline. Try again when you have signal, or type it."
        case .rejected(let message):
            return message
        case .unavailable:
            return "That did not go through. Try again, or type it."
        }
    }

    /// Whether the same photo could work a second time.
    var canRetry: Bool {
        self == .offline || self == .unavailable
    }
}

#if DEBUG
/// Fixed answers for screenshots and tests. A note with "stone" is not food, and one with "offline" fails.
struct DemoReader: MealReading {
    func meal(jpeg: Data?, note: String?) async throws -> MealDraft {
        try await Task.sleep(for: .seconds(1.2))
        let note = note ?? ""
        if note.contains("offline") {
            throw ReadProblem.offline
        }
        if note.contains("stone") {
            return MealDraft(isFood: false, title: "", estimateKcal: 0, items: [], questions: [])
        }
        return MealDraft(
            isFood: true, title: "Chicken rice bowl", estimateKcal: 620,
            items: [MealItem(name: "Rice", kcal: 260), MealItem(name: "Grilled chicken", kcal: 230), MealItem(name: "Avocado and salad", kcal: 130)],
            questions: [
                MealQuestion(
                    id: "q1", text: "Was there a dressing?",
                    options: [.init(label: "As pictured", kcalDelta: 0), .init(label: "A little", kcalDelta: 60), .init(label: "Plenty", kcalDelta: 140)],
                    defaultIndex: 0
                ),
                MealQuestion(
                    id: "q2", text: "Did you eat all of it?",
                    options: [.init(label: "All of it", kcalDelta: 0), .init(label: "Half", kcalDelta: -310)], defaultIndex: 0
                ),
            ]
        )
    }

    func weight(jpeg: Data) async throws -> WeightReading {
        try await Task.sleep(for: .seconds(1.2))
        return WeightReading(kg: 65.8, shownAs: "65.8 kg")
    }

    /// Slow on purpose, so a test can log a set meanwhile.
    func machine(jpeg: Data, unit: WeightUnit) async throws -> MachineReading {
        try await Task.sleep(for: .seconds(6))
        let stack = (1...13).map { Double($0) * 7 }
        return MachineReading(kind: .stack, unit: .kg, weights: stack, addOn: nil, sure: true)
    }
}
#endif
#endif
