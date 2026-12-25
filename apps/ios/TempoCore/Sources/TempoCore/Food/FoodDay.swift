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

    /// The same time of day on another food day, for adding to an earlier one.
    public static func instant(on day: LocalDay, now: Date, in zone: TimeZone) -> Date {
        let today = self.day(of: now, in: zone)
        guard day != today else {
            return now
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        if let moved = calendar.date(byAdding: .day, value: day - today, to: now), self.day(of: moved, in: zone) == day {
            return moved
        }
        // Daylight saving can push a time close to the rollover into the next food day; noon is always safe.
        let (year, month, dayOfMonth) = day.ymd
        return calendar.date(from: DateComponents(year: year, month: month, day: dayOfMonth, hour: 12)) ?? now
    }

    /// A future phone time becomes now, so clock drift cannot cross the rollover.
    public static func notAhead(_ instant: Date, now: Date) -> Date {
        min(instant, now)
    }
}
