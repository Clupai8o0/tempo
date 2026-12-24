import TempoCore

/// A person's own weight, always to the tenth a scale shows.
enum BodyWords {
    /// "66.2"
    static func text(_ kg: Double, _ unit: WeightUnit) -> String {
        Copy.number(unit.bodyFromKg(kg))
    }

    /// "66.2 kg"
    static func full(_ kg: Double, _ unit: WeightUnit) -> String {
        "\(text(kg, unit)) \(unit.rawValue)"
    }
}
