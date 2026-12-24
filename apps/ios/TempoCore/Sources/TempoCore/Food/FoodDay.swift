import Foundation

/// The day a meal or weigh-in belongs to: a 1:30 am snack counts for the night before.
public enum FoodDay {
    /// The local wall-clock hour at which a new food day starts.
    public static let rolloverHour = 4

    /// The food day of an instant in a zone. Reads the wall clock, so daylight saving cannot shift it.
    public static func day(of instant: Date, in zone: TimeZone) -> LocalDay {
        let wall = instant.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: instant))
        let day = LocalDay(instant, in: zone)
        let hour = Int(((wall - Double(day.number) * 86_400) / 3600).rounded(.down))
        return hour < rolloverHour ? day + -1 : day
    }

    /// A future phone time becomes now, so clock drift cannot cross the rollover.
    public static func notAhead(_ instant: Date, now: Date) -> Date {
        min(instant, now)
    }
}
