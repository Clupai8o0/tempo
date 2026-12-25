import Foundation

/// One line of a meal's breakdown.
public struct MealItem: Codable, Sendable, Hashable {
    public var name: String
    public var kcal: Int

    public init(name: String, kcal: Int) {
        self.name = name
        self.kcal = kcal
    }
}

/// One answer to a follow-up question, with the calories it adds or removes.
public struct MealOption: Codable, Sendable, Hashable {
    public var label: String
    public var kcalDelta: Int

    enum CodingKeys: String, CodingKey {
        case label, kcalDelta = "kcal_delta"
    }

    public init(label: String, kcalDelta: Int) {
        self.label = label
        self.kcalDelta = kcalDelta
    }
}

/// A multiple-choice question that pins the number down; the default option's change is 0.
public struct MealQuestion: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var text: String
    public var options: [MealOption]
    public var defaultIndex: Int

    enum CodingKeys: String, CodingKey {
        case id, text, options, defaultIndex = "default_index"
    }

    public init(id: String, text: String, options: [MealOption], defaultIndex: Int) {
        self.id = id
        self.text = text
        self.options = options
        self.defaultIndex = defaultIndex
    }
}

/// The option picked for a question, both by position.
public struct MealAnswer: Codable, Sendable, Hashable {
    public var question: Int
    public var option: Int

    public init(question: Int, option: Int) {
        self.question = question
        self.option = option
    }
}

/// What the model saw, after tidying. `isFood` false means every other field is empty.
public struct MealDraft: Codable, Sendable, Hashable {
    public var isFood: Bool
    public var title: String
    public var estimateKcal: Int
    public var items: [MealItem]
    public var questions: [MealQuestion]

    enum CodingKeys: String, CodingKey {
        case isFood = "is_food", title, estimateKcal = "estimate_kcal", items, questions
    }

    public init(isFood: Bool, title: String, estimateKcal: Int, items: [MealItem], questions: [MealQuestion]) {
        self.isFood = isFood
        self.title = title
        self.estimateKcal = estimateKcal
        self.items = items
        self.questions = questions
    }
}

/// The model's answer before tidying; its numbers are not trusted.
public struct RawMeal: Codable, Sendable, Hashable {
    /// A breakdown line as the model wrote it.
    public struct Item: Codable, Sendable, Hashable {
        public var name: String
        public var kcal: Double
    }
    /// An option as the model wrote it.
    public struct Option: Codable, Sendable, Hashable {
        public var label: String
        public var kcalDelta: Double
        enum CodingKeys: String, CodingKey {
            case label, kcalDelta = "kcal_delta"
        }
    }
    /// A question as the model wrote it.
    public struct Question: Codable, Sendable, Hashable {
        public var text: String
        public var options: [Option]
    }

    public var isFood: Bool
    public var title: String
    public var estimateKcal: Double
    public var items: [Item]
    public var questions: [Question]

    enum CodingKeys: String, CodingKey {
        case isFood = "is_food", title, estimateKcal = "estimate_kcal", items, questions
    }
}

/// Why a meal cannot be logged or changed.
public enum MealError: Error, Sendable, Hashable {
    case kcalOutOfRange, answerEveryQuestion, noFood, badName, tooManyItems
}

/// Meal arithmetic: answers, line edits and typed totals.
public enum Meals {
    /// What a whole meal is clamped to.
    public static let kcalRange = 0...10_000

    /// Tidies a model answer and re-bases each question so its default changes nothing.
    public static func normalize(_ raw: RawMeal) -> MealDraft {
        if !raw.isFood {
            return MealDraft(isFood: false, title: "", estimateKcal: 0, items: [], questions: [])
        }
        var estimate = raw.estimateKcal
        let kept = raw.questions.filter { $0.options.count >= 2 }.prefix(3)
        let questions = kept.enumerated().map { index, question in
            var options = question.options.prefix(4).map {
                MealOption(label: trimmed($0.label), kcalDelta: integer($0.kcalDelta, -2000...2000))
            }
            var defaultIndex = options.firstIndex { $0.kcalDelta == 0 } ?? -1
            if defaultIndex == -1 {
                defaultIndex = 0
                for i in options.indices where abs(options[i].kcalDelta) < abs(options[defaultIndex].kcalDelta) {
                    defaultIndex = i
                }
                let base = options[defaultIndex].kcalDelta
                estimate += Double(base)
                for i in options.indices {
                    options[i].kcalDelta = integer(Double(options[i].kcalDelta - base), -2000...2000)
                }
            }
            return MealQuestion(id: "q\(index + 1)", text: trimmed(question.text), options: options, defaultIndex: defaultIndex)
        }
        let title = cut(trimmed(raw.title), to: 60)
        // A zero line is the model padding the list, never food worth showing.
        let items = raw.items.prefix(6)
            .map { MealItem(name: trimmed($0.name), kcal: integer($0.kcal, 0...5000)) }
            .filter { $0.kcal > 0 && !$0.name.isEmpty }
        // "Meal" is stored data, matching the server, so an untitled meal reads the same everywhere.
        return MealDraft(
            isFood: true, title: title.isEmpty ? "Meal" : title, estimateKcal: integer(estimate, 0...5000),
            items: items, questions: questions
        )
    }

    /// The draft's total for the chosen options; a typed number replaces the arithmetic.
    public static func kcal(_ draft: MealDraft, choices: [Int], override: Int?) throws -> Int {
        if let override {
            guard kcalRange.contains(override) else {
                throw MealError.kcalOutOfRange
            }
            return override
        }
        guard choices.count == draft.questions.count,
              zip(choices, draft.questions).allSatisfy({ $1.options.indices.contains($0) }) else {
            throw MealError.answerEveryQuestion
        }
        guard draft.isFood else {
            throw MealError.noFood
        }
        let total = zip(choices, draft.questions).reduce(draft.estimateKcal) { $0 + $1.1.options[$1.0].kcalDelta }
        return clamp(total)
    }

    /// The number saved when logging: line edits move it by their change only, a typed number wins.
    public static func loggedKcal(_ draft: MealDraft, choices: [Int], override: Int?, items: [MealItem]?) throws -> Int {
        let total = try kcal(draft, choices: choices, override: override)
        guard override == nil, let items else {
            return total
        }
        return clamp(total + sum(items) - sum(draft.items))
    }

    /// The number after editing a saved meal. A typed `kcal` wins over the lines.
    public static func updatedKcal(stored: Int, storedItems: [MealItem], kcal: Int?, items: [MealItem]?) throws -> Int {
        if let kcal {
            guard kcalRange.contains(kcal) else {
                throw MealError.kcalOutOfRange
            }
            return kcal
        }
        guard let items else {
            return stored
        }
        return clamp(stored + sum(items) - sum(storedItems))
    }

    /// Trims and checks lines the person typed: names of 1 to 60, 0 to 5000 kcal, at most 12.
    public static func cleanItems(_ items: [MealItem]) throws -> [MealItem] {
        guard items.count <= 12 else {
            throw MealError.tooManyItems
        }
        let clean = items.map { MealItem(name: trimmed($0.name), kcal: $0.kcal) }
        guard clean.allSatisfy({ (1...60).contains($0.name.utf16.count) }) else {
            throw MealError.badName
        }
        guard clean.allSatisfy({ (0...5000).contains($0.kcal) }) else {
            throw MealError.kcalOutOfRange
        }
        return clean
    }

    static func clamp(_ kcal: Int) -> Int {
        min(max(kcal, kcalRange.lowerBound), kcalRange.upperBound)
    }

    fileprivate static func sum(_ items: [MealItem]) -> Int {
        items.reduce(0) { $0 + $1.kcal }
    }

    /// The first `limit` UTF-16 units, which is how the server counts, never ending in half a character.
    public static func cut(_ text: String, to limit: Int) -> String {
        var units = 0
        return String(String.UnicodeScalarView(text.unicodeScalars.prefix { scalar in
            units += UTF16.width(scalar)
            return units <= limit
        }))
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func integer(_ value: Double, _ range: ClosedRange<Int>) -> Int {
        let rounded = roundHalfUp(value.isFinite ? value : 0)
        return Int(min(max(rounded, Double(range.lowerBound)), Double(range.upperBound)))
    }
}

/// A meal's lines, answers and saved number. The number is stored, never recomputed later.
public struct Breakdown: Codable, Sendable, Hashable {
    public private(set) var items: [MealItem]
    public var questions: [MealQuestion]
    public var answers: [MealAnswer]
    public var estimateKcal: Int
    public private(set) var totalKcal: Int

    enum CodingKeys: String, CodingKey {
        case items, questions, answers, estimateKcal = "estimate_kcal", totalKcal = "total_kcal"
    }

    public init(items: [MealItem], questions: [MealQuestion], answers: [MealAnswer], estimateKcal: Int, totalKcal: Int) {
        self.items = items
        self.questions = questions
        self.answers = answers
        self.estimateKcal = estimateKcal
        self.totalKcal = Meals.clamp(totalKcal)
    }

    /// A number the person typed, with nothing behind it.
    public static func typed(_ kcal: Int, items: [MealItem] = []) -> Breakdown {
        Breakdown(items: items, questions: [], answers: [], estimateKcal: Meals.clamp(kcal), totalKcal: kcal)
    }

    /// A draft as logged: `choices[i]` answers `draft.questions[i]`.
    public init(draft: MealDraft, choices: [Int], override: Int? = nil, items: [MealItem]? = nil) throws {
        totalKcal = try Meals.loggedKcal(draft, choices: choices, override: override, items: items)
        self.items = items ?? draft.items
        questions = draft.questions
        // With a typed total the choices are not checked, so keep only real ones.
        answers = zip(choices, draft.questions).enumerated().compactMap { index, pair in
            pair.1.options.indices.contains(pair.0) ? MealAnswer(question: index, option: pair.0) : nil
        }
        estimateKcal = draft.estimateKcal
    }

    /// Replaces the lines, moving the total by the change in their sum only.
    public mutating func setItems(_ new: [MealItem]) {
        totalKcal = Meals.clamp(totalKcal + new.reduce(0) { $0 + $1.kcal } - items.reduce(0) { $0 + $1.kcal })
        items = new
    }

    /// A typed total wins; it is clamped to 0...10000.
    public mutating func setTotal(_ kcal: Int) {
        totalKcal = Meals.clamp(kcal)
    }
}

/// A meal's total while its lines and answers change. Only the number shown is held to the limits, so a line that
/// passes through 0 or a huge number on its way to the right one leaves nothing behind.
public struct RunningTotal: Sendable, Hashable {
    private let kcal: Int
    private let parts: Int

    /// Starts from a stored or typed total and what it is made of right now.
    public init(_ kcal: Int, parts items: [MealItem], answers: Int = 0) {
        self.kcal = kcal
        parts = Meals.sum(items) + answers
    }

    /// The total for these parts: the start, moved by what has changed since.
    public func kcal(parts items: [MealItem], answers: Int = 0) -> Int {
        Meals.clamp(kcal + Meals.sum(items) + answers - parts)
    }
}
