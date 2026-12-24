import Foundation
import TempoCore

/// Dates, weights and counts as the app writes them. The app speaks English only, so the forms are fixed.
enum Copy {
    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    private static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    /// "Wednesday"
    static func weekday(_ day: LocalDay) -> String {
        weekdays[day.weekday - 1]
    }

    /// "Wednesday" for ISO weekday 3.
    static func weekday(_ number: Int) -> String {
        weekdays[(number - 1) % 7]
    }

    /// "November"
    static func month(_ day: LocalDay) -> String {
        months[day.ymd.month - 1]
    }

    /// "12 Nov"
    static func short(_ day: LocalDay) -> String {
        "\(day.ymd.day) \(month(day).prefix(3))"
    }

    /// "12 November"
    static func date(_ day: LocalDay) -> String {
        "\(day.ymd.day) \(month(day))"
    }

    /// "Wednesday 12 November"
    static func long(_ day: LocalDay) -> String {
        "\(weekday(day)) \(date(day))"
    }

    /// "Wed 11 Nov", with the year once it is not this one.
    static func listed(_ day: LocalDay, today: LocalDay) -> String {
        let text = "\(weekday(day).prefix(3)) \(short(day))"
        return day.ymd.year == today.ymd.year ? text : "\(text) \(day.ymd.year)"
    }

    /// "today", "yesterday", "on Monday" or "on 12 Nov".
    static func ago(_ day: LocalDay, today: LocalDay) -> String {
        switch today - day {
        case 0:
            return "today"
        case 1:
            return "yesterday"
        case 2...6:
            return "on \(weekday(day))"
        default:
            return "on \(short(day))"
        }
    }

    /// "82.5", "100", "1.25": at most two decimals and never a trailing zero.
    static func number(_ value: Double) -> String {
        let cents = (value * 100).rounded()
        if cents.truncatingRemainder(dividingBy: 100) == 0 {
            return String(Int(cents / 100))
        }
        let text = String(format: "%.2f", cents / 100)
        return text.hasSuffix("0") ? String(text.dropLast()) : text
    }

    /// "2,140"
    static func grouped(_ value: Int) -> String {
        let digits = String(abs(value))
        var out = ""
        for (index, digit) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 {
                out.append(",")
            }
            out.append(digit)
        }
        return (value < 0 ? "-" : "") + out
    }

    /// "820", "4.2k", "12k"
    static func compact(_ value: Double) -> String {
        if value < 1000 {
            return grouped(Int(value.rounded()))
        }
        let thousands = (value / 100).rounded() / 10
        return thousands >= 100 ? "\(Int(thousands.rounded()))k" : "\(number(thousands))k"
    }

    /// "1 set", "3 sets"
    static func count(_ value: Int, _ one: String, _ many: String? = nil) -> String {
        "\(grouped(value)) \(value == 1 ? one : many ?? one + "s")"
    }

    /// "45 min", "1 h 5 min"
    static func minutes(_ minutes: Int) -> String {
        if minutes < 60 {
            return "\(minutes) min"
        }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// Reads what a person typed as a number; a comma counts as the decimal point.
    static func parse(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(clean), value.isFinite, value >= 0 else {
            return nil
        }
        return value
    }

    /// Minutes and seconds: "1:30", "0:48".
    static func clock(_ seconds: Int) -> String {
        "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    /// "a, b and c"
    static func list(_ words: [String]) -> String {
        guard let last = words.last else {
            return ""
        }
        return words.count == 1 ? last : words.dropLast().joined(separator: ", ") + " and " + last
    }
}

extension WeightUnit {
    /// The number alone, in this unit: "82.5".
    func text(_ kg: Double) -> String {
        Copy.number(fromKg(kg))
    }

    /// "82.5 kg"
    func full(_ kg: Double) -> String {
        "\(text(kg)) \(rawValue)"
    }

    /// Volume is large, so it is shown in whole units: "4,210".
    func total(_ kg: Double) -> String {
        Copy.grouped(Int(amount(kg).rounded()))
    }

    /// Kilograms as an exact amount of this unit, for totals and charts.
    func amount(_ kg: Double) -> Double {
        self == .kg ? kg : kg / 0.45359237
    }
}

/// How sets read in words, for one move.
struct SetWords {
    let move: Move?
    let unit: WeightUnit

    private var hold: Bool { move?.hold ?? false }
    private var weighted: Bool { (move?.baseKg ?? 0) > 0 }

    /// "82.5 x 5", "12 reps", "40 s"
    func one(_ set: SetFact) -> String {
        if hold {
            return "\(set.reps) s"
        }
        if set.weightKg > 0 || weighted {
            return "\(unit.text(set.weightKg)) x \(set.reps)"
        }
        return Copy.count(set.reps, "rep")
    }

    /// "82.5 x 5, 5, 4" when the weight never changed, else each set in full.
    func many(_ sets: [SetFact]) -> String {
        guard let first = sets.first else {
            return ""
        }
        if hold {
            return sets.map { "\($0.reps) s" }.joined(separator: ", ")
        }
        if sets.allSatisfy({ $0.weightKg == first.weightKg }) {
            let reps = sets.map { String($0.reps) }.joined(separator: ", ")
            return first.weightKg > 0 || weighted ? "\(unit.text(first.weightKg)) x \(reps)" : "\(reps) reps"
        }
        return sets.map(one).joined(separator: ", ")
    }

    /// The set worth remembering: the heaviest, then the most reps. Less help is better on an assisted move.
    static func top(_ sets: [SetFact], assisted: Bool = false) -> SetFact? {
        sets.max { a, b in
            let (x, y) = assisted ? (-a.weightKg, -b.weightKg) : (a.weightKg, b.weightKg)
            return (x, a.reps) < (y, b.reps)
        }
    }

    /// "3 x 8 at 60 kg", "3 x 40 s", "3 x 12"
    func plan(sets: Int, reps: Int?, weightKg: Double?) -> String {
        let amount = reps ?? move?.reps ?? 8
        if hold {
            return "\(sets) x \(amount) s"
        }
        if let weightKg, weightKg > 0 {
            return "\(sets) x \(amount) at \(unit.full(weightKg))"
        }
        return "\(sets) x \(amount)"
    }
}
