/// The unit a person types weights in. Every rule works in kg.
public enum WeightUnit: String, Codable, Sendable, CaseIterable {
    case kg, lb

    /// Kilograms for a typed value, kept to 3 decimals.
    public func toKg(_ typed: Double) -> Double {
        switch self {
        case .kg: (typed * 1000).rounded() / 1000
        case .lb: (typed * 0.45359237 * 1000).rounded() / 1000
        }
    }

    /// What to show for stored kilograms: kg as they are, lb to the nearest 0.25.
    public func fromKg(_ kg: Double) -> Double {
        switch self {
        case .kg: kg
        case .lb: Self.rounded(kg / 0.45359237)
        }
    }

    /// Typed weights land on the nearest 0.25 of their own unit.
    public static func rounded(_ typed: Double) -> Double {
        (typed * 4).rounded() / 4
    }
}

/// A weight exactly as the person typed it, so 135 lb never comes back as 134.99.
public struct EnteredWeight: Codable, Sendable, Hashable {
    public var value: Double
    public var unit: WeightUnit

    /// Rounds the value to the nearest 0.25 of its unit.
    public init(value: Double, unit: WeightUnit) {
        self.value = WeightUnit.rounded(value)
        self.unit = unit
    }

    public var kg: Double {
        unit.toKg(value)
    }
}
