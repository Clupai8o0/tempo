import Foundation

/// The stops of a number dial. Stop 0 is the number it opened on, so every stop is one the steppers would reach too.
public struct DialScale: Sendable, Hashable {
    /// The number at stop 0.
    public let start: Double
    public let step: Double
    public let bounds: ClosedRange<Double>
    /// Every stop. The first and last sit on the bounds, even when the step does not land there.
    public let stops: ClosedRange<Int>
    /// Stops from one written number to the next.
    private let every: Int
    /// The first stop after 0 whose number is written.
    private let written: Int
    private let values: [Double]?
    private let startIndex: Int

    /// A dial from `bounds`, opened on `start`.
    public init(start: Double, step: Double, bounds: ClosedRange<Double>) {
        let step = step.isFinite && step > 0 ? step : 1
        let start = start.isFinite ? min(max(start, bounds.lowerBound), bounds.upperBound) : bounds.lowerBound
        self.start = start
        self.step = step
        self.bounds = bounds
        values = nil
        startIndex = 0
        let down = Self.count((start - bounds.lowerBound) / step)
        let up = Self.count((bounds.upperBound - start) / step)
        stops = -down...up
        // Quarters read best in fours (2.5 to 10, 1.25 to 5, 5 to 20), whole steps in fives.
        let every = [0.25, 1.25, 2.5, 5].contains(step) ? 4 : 5
        self.every = every
        let round = step * Double(every)
        written = (0..<every).first { stop in
            let over = (start + Double(stop) * step) / round
            return abs(over - over.rounded()) < 0.000_1
        } ?? 0
    }

    /// A dial of explicit settings. Stop 0 is start, including when it lies between settings.
    public init(start: Double, values: [Double]) {
        var clean = Array(Set(values.filter(\.isFinite))).sorted()
        let start = start.isFinite ? start : (clean.first ?? 0)
        // Keep the exact start at zero even if conversion put a setting just beside it.
        if !clean.contains(start) {
            if let closest = clean.indices.min(by: { abs(clean[$0] - start) < abs(clean[$1] - start) }),
               abs(clean[closest] - start) < 0.000_5 {
                clean.remove(at: closest)
            }
            clean.append(start)
            clean.sort()
        }
        let index = clean.firstIndex(of: start) ?? 0
        self.start = start
        step = 1
        bounds = (clean.first ?? start)...(clean.last ?? start)
        stops = -index...(clean.count - index - 1)
        every = 1
        written = 0
        self.values = clean
        startIndex = index
    }

    /// Stops needed to cover a distance; a sliver from rounding is not one.
    private static func count(_ steps: Double) -> Int {
        Int((steps - 0.000_1).rounded(.up))
    }

    /// The number at a stop.
    public func value(at stop: Int) -> Double {
        if let values {
            let held = min(max(stop, stops.lowerBound), stops.upperBound)
            return values[startIndex + held]
        }
        let raw = start + Double(stop) * step
        return min(max((raw * 1000).rounded() / 1000, bounds.lowerBound), bounds.upperBound)
    }

    /// The stop that shows a number, or nil when the number is between two stops.
    public func stop(for value: Double) -> Int? {
        guard value.isFinite else {
            return nil
        }
        if let values {
            let exact = values.firstIndex(of: value)
            let closest = values.indices.min { abs(values[$0] - value) < abs(values[$1] - value) }
            guard let index = exact ?? closest, abs(values[index] - value) < 0.000_5 else {
                return nil
            }
            return index - startIndex
        }
        let near = Int(min(max(((value - start) / step).rounded(), Double(stops.lowerBound)), Double(stops.upperBound)))
        return [near, near - 1, near + 1].first { stops.contains($0) && abs(self.value(at: $0) - value) < 0.000_5 }
    }

    /// Whether a stop has its number written under it.
    public func isWritten(_ stop: Int) -> Bool {
        (stop - written) % every == 0
    }
}

/// When letting go of a slide counts as doing it.
public enum SlideToLog {
    /// True past 60% of the way, or for a flick that would carry it past 75%.
    /// A short jab never counts, and neither does letting go while moving back.
    public static func logs(moved: Double, speed: Double, length: Double) -> Bool {
        guard length > 0, moved.isFinite, speed.isFinite, speed > -200 else {
            return false
        }
        let way = moved / length
        return way >= 0.6 || (way >= 0.2 && (moved + speed * 0.2) / length >= 0.75)
    }
}

/// Changing a rest by sliding along it.
public enum RestSlide {
    /// Points of travel for each 5 seconds.
    private static let points = 12.0
    /// The most rest that can be left after a slide.
    private static let most = 600.0

    /// Seconds to add (or take away) for a slide, in fives. Never more than there is to take, and never past 10 minutes.
    public static func seconds(moved: Double, left: Double) -> Int {
        guard moved.isFinite, left.isFinite else {
            return 0
        }
        let raw = (moved / points).rounded(.towardZero) * 5
        return Int(min(max(raw, -max(left, 0).rounded(.up)), max(0, most - left)))
    }
}
