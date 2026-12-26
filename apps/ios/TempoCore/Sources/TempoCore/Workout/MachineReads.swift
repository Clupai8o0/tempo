import Foundation

/// Settings read from a machine photo. Unclear or unsupported equipment gives no machine.
public struct MachineReading: Codable, Sendable, Hashable {
    /// Equipment the reader recognized.
    public enum Kind: String, Codable, Sendable {
        case stack, dumbbells, unmarked, plates, none

        /// Future kinds count as unsupported equipment.
        public init(from decoder: any Decoder) throws {
            let value = try decoder.singleValueContainer().decode(String.self)
            self = Kind(rawValue: value) ?? .none
        }
    }

    public var kind: Kind
    public var unit: WeightUnit?
    public var weights: [Double]
    public var addOn: Double?
    public var sure: Bool

    public init(kind: Kind, unit: WeightUnit?, weights: [Double], addOn: Double?, sure: Bool) {
        self.kind = kind
        self.unit = unit
        self.weights = weights
        self.addOn = addOn
        self.sure = sure
    }

    private enum CodingKeys: String, CodingKey {
        case kind, unit, weights, addOn = "add_on", sure
    }

    /// A machine or dumbbell rack uses its printed unit, falling back to the person's unit.
    public func machine(unit: WeightUnit) -> Machine? {
        guard kind == .stack || kind == .dumbbells else {
            return nil
        }
        return Machine(unit: self.unit ?? unit, weights: weights, addOn: addOn)
    }
}

/// Request and reply values for reading equipment photos. Does no networking.
public enum MachineReads {
    /// A JPEG with the unit to prefer when no unit is printed.
    public static func body(jpeg: Data, preferUnit: WeightUnit) throws -> Data {
        try JSONEncoder().encode([
            "image_base64": jpeg.base64EncodedString(), "media_type": "image/jpeg", "prefer_unit": preferUnit.rawValue,
        ])
    }

    /// The settings in a reply, using the same failure handling as food reads.
    public static func reading(status: Int, data: Data) throws -> MachineReading {
        try FoodReads.decode(MachineReading.self, status: status, data: data)
    }
}
