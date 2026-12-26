import Foundation

/// The weights one machine can be set to, for one exercise.
public struct Machine: Codable, Sendable, Hashable {
    /// The unit printed on the machine.
    public let unit: WeightUnit
    /// Ascending, unique printed weights, rounded to two decimals, with at most 80 settings.
    public let weights: [Double]
    /// A small extra weight that fits any setting, from 0.05 up and smaller than the largest gap.
    public let addOn: Double?

    // Stored kilos keep three decimals, so the same weight can be a thousandth off.
    static let toleranceKg = 0.001_001

    /// Cleans printed settings; fewer than two usable weights gives no machine.
    public init?(unit: WeightUnit, weights: [Double], addOn: Double? = nil) {
        let clean = Array(Set(weights.filter { $0.isFinite && $0 > 0 && unit.toKg($0) <= 500 }
            .map { ($0 * 100).rounded() / 100 }
            .filter { $0 > 0 && unit.toKg($0) <= 500 })).sorted()
        guard clean.count >= 2 else {
            return nil
        }
        self.unit = unit
        self.weights = Array(clean.prefix(80))
        let largestGap = zip(self.weights, self.weights.dropFirst()).map { $1 - $0 }.max() ?? 0
        self.addOn = addOn.flatMap { value in
            guard value.isFinite, value >= 0.05, value < largestGap - 0.005 else {
                return nil
            }
            return (value * 1000).rounded() / 1000
        }
    }

    /// By hand. The last weight is `highest` even when the step does not land on it.
    public init?(unit: WeightUnit, lowest: Double, highest: Double, step: Double, addOn: Double? = nil) {
        guard lowest.isFinite, highest.isFinite, step.isFinite, lowest > 0, highest > lowest, step > 0,
              unit.toKg(highest) <= 500 else {
            return nil
        }
        var weights = [lowest]
        // Leave room for the highest setting, and never loop over an untrusted range.
        for index in 1..<79 {
            let weight = lowest + Double(index) * step
            if weight >= highest {
                break
            }
            weights.append(weight)
        }
        weights.append(highest)
        self.init(unit: unit, weights: weights, addOn: addOn)
    }

    /// Every setting, with and without the add-on, ascending and unique.
    public var stops: [Double] {
        let extra = addOn.map { addOn in weights.map { (($0 + addOn) * 1000).rounded() / 1000 }.filter { kg($0) <= 500 } } ?? []
        // Settings closer than a hundredth are one setting.
        return (weights + extra).sorted().reduce(into: []) { result, stop in
            if result.last.map({ stop - $0 > 0.009 }) ?? true {
                result.append(stop)
            }
        }
    }

    /// The usual gap between stops in kg, using the median.
    public var stepKg: Double {
        let values = stops
        let gaps = zip(values, values.dropFirst()).map { kg($1) - kg($0) }.sorted()
        let middle = gaps.count / 2
        let median = gaps.count.isMultiple(of: 2) ? (gaps[middle - 1] + gaps[middle]) / 2 : gaps[middle]
        return (median * 1000).rounded() / 1000
    }

    /// The common printed gap, or nil for uneven settings.
    public var evenStep: Double? {
        let gap = weights[1] - weights[0]
        guard zip(weights, weights.dropFirst()).allSatisfy({ abs(($1 - $0) - gap) < 0.000_1 }) else {
            return nil
        }
        return (gap * 100).rounded() / 100
    }

    /// Settings shown exactly as a draft set on each stop would show them, without duplicates.
    public func shown(in unit: WeightUnit) -> [Double] {
        var seen: Set<Double> = []
        return stops.map { shown($0, in: unit) }.filter { seen.insert($0).inserted }
    }

    /// Stored kilograms for one printed stop.
    public func kg(_ stop: Double) -> Double {
        unit.toKg(stop)
    }

    /// The nearest printed stop; ties go lower.
    public func nearest(toKg weight: Double) -> Double {
        let values = stops
        if weight >= kg(values[values.count - 1]) {
            return values[values.count - 1]
        }
        return values.dropFirst().reduce(values[0]) { best, stop in
            abs(kg(stop) - weight) < abs(kg(best) - weight) - 0.000_001 ? stop : best
        }
    }

    /// The printed stop `steps` away; between settings, one step reaches the next in that direction.
    public func stop(fromKg weight: Double, by steps: Int) -> Double {
        let values = stops
        guard steps != 0 else {
            return nearest(toKg: weight)
        }
        let near = values.firstIndex(of: nearest(toKg: weight)).flatMap { has(values[$0], kg: weight) ? $0 : nil }
        let base: Int
        if let near {
            base = near
        } else if steps > 0 {
            base = (values.firstIndex { kg($0) > weight } ?? values.count) - 1
        } else {
            base = (values.lastIndex { kg($0) < weight } ?? -1) + 1
        }
        let held = min(max(steps, -values.count), values.count)
        return values[min(max(base + held, 0), values.count - 1)]
    }

    /// The setting a tap on plus or minus reaches. Nil for a typed weight outside the stack when the tap points farther
    /// away from it, so it stays put.
    func next(fromKg weight: Double, by steps: Int) -> Double? {
        let stop = stop(fromKg: weight, by: steps)
        let wrongWay = (steps > 0 && kg(stop) < weight) || (steps < 0 && kg(stop) > weight)
        return wrongWay ? nil : stop
    }

    /// The same tap as a weight, for a set of an earlier session or a line of a plan.
    public func stepped(fromKg weight: Double, by steps: Int) -> (kg: Double, entered: EnteredWeight?)? {
        next(fromKg: weight, by: steps).map { (kg($0), entered($0)) }
    }

    /// True when a weight in kilos is this setting.
    func has(_ stop: Double, kg weight: Double) -> Bool {
        abs(kg(stop) - weight) <= Self.toleranceKg
    }

    /// Decoded settings pass through the same cleaning as settings entered by hand.
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let unit = try fields.decode(WeightUnit.self, forKey: .unit)
        let weights = try fields.decode([Double].self, forKey: .weights)
        let addOn = try fields.decodeIfPresent(Double.self, forKey: .addOn)
        guard let machine = Machine(unit: unit, weights: weights, addOn: addOn) else {
            throw DecodingError.dataCorruptedError(forKey: .weights, in: fields, debugDescription: "A machine needs two settings.")
        }
        self = machine
    }

    private enum CodingKeys: String, CodingKey {
        case unit, weights, addOn
    }

    func entered(_ stop: Double) -> EnteredWeight? {
        guard unit == .lb, WeightUnit.rounded(stop) == stop else {
            return nil
        }
        return EnteredWeight(value: stop, unit: .lb)
    }

    func shown(_ stop: Double, in unit: WeightUnit) -> Double {
        DraftSet(id: "", weightKg: kg(stop), reps: 0, entered: entered(stop)).shown(in: unit)
    }
}
