import Foundation

/// The few facts about a move that the rules need. Every fixture's `move` decodes into this.
public struct MoveTraits: Sendable, Hashable, Codable {
    public var slug: String
    public var equipment: String
    public var baseKg: Double
    public var reps: Int
    public var hold: Bool
    public var assisted: Bool

    enum CodingKeys: String, CodingKey {
        case slug, equipment, baseKg = "base_kg", reps, hold, assisted
    }

    public init(slug: String, equipment: String, baseKg: Double, reps: Int, hold: Bool = false, assisted: Bool = false) {
        self.slug = slug
        self.equipment = equipment
        self.baseKg = baseKg
        self.reps = reps
        self.hold = hold
        self.assisted = assisted
    }

    /// Start weight above 0, not a hold and not assisted: heaviest weight and e1RM mean something.
    public var isLoaded: Bool {
        baseKg > 0 && !hold && !assisted
    }
}

/// One catalogue move (`packages/catalog/v1/moves.json`) or one the person made.
public struct Move: Sendable, Hashable, Codable, Identifiable {
    public var slug: String
    /// The catalogue's own name, which can be too long for a row on a phone.
    public var fullName: String
    /// What to call it on screen, for the moves whose own name is too long.
    public var short: String?
    public var muscle: String
    public var primary: [String]
    public var secondary: [String]
    public var equipment: String
    public var kind: String
    public var pattern: String
    public var level: String
    public var hold: Bool
    public var reps: Int
    public var baseKg: Double
    public var assisted: Bool
    public var cues: [String]
    public var loads: [String]
    public var seated: Bool
    public var kit: [String]
    public var staple: Bool

    enum CodingKeys: String, CodingKey {
        case slug, fullName = "name", short, muscle, primary, secondary, equipment, kind, pattern, level, hold, reps
        case baseKg = "base_kg"
        case assisted, cues, loads, seated, kit, staple
    }

    public init(
        slug: String, name: String, short: String? = nil, muscle: String, primary: [String] = [], secondary: [String] = [],
        equipment: String, kind: String = "strength", pattern: String = "", level: String = "beginner",
        hold: Bool = false, reps: Int, baseKg: Double, assisted: Bool = false, cues: [String] = [],
        loads: [String] = [], seated: Bool = false, kit: [String] = [], staple: Bool = false
    ) {
        self.slug = slug
        fullName = name
        self.short = short
        self.muscle = muscle
        self.primary = primary
        self.secondary = secondary
        self.equipment = equipment
        self.kind = kind
        self.pattern = pattern
        self.level = level
        self.hold = hold
        self.reps = reps
        self.baseKg = baseKg
        self.assisted = assisted
        self.cues = cues
        self.loads = loads
        self.seated = seated
        self.kit = kit
        self.staple = staple
    }

    public var id: String { slug }
    /// The name on screen.
    public var name: String { short ?? fullName }
    public var isCustom: Bool { slug.hasPrefix("custom-") }

    public var traits: MoveTraits {
        MoveTraits(slug: slug, equipment: equipment, baseKg: baseKg, reps: reps, hold: hold, assisted: assisted)
    }
}

/// One set as the rules see it. For a hold, `reps` carries the seconds, as in the fixtures.
public struct SetFact: Sendable, Hashable, Codable {
    public var weightKg: Double
    public var reps: Int
    public var rpe: Double?

    enum CodingKeys: String, CodingKey {
        case weightKg = "weight_kg", reps, rpe
    }

    public init(weightKg: Double, reps: Int, rpe: Double? = nil) {
        self.weightKg = weightKg
        self.reps = reps
        self.rpe = rpe
    }
}
