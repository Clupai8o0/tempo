import Foundation
import TempoCore

extension PhotoPose {
    var title: String {
        switch self {
        case .front:
            return "Front"
        case .side:
            return "Side"
        case .back:
            return "Back"
        }
    }
}

/// What the app says about progress pictures: dates and counts, never how a body looks.
@MainActor
enum PictureWords {
    /// "8, last one on Monday"
    static func note(_ app: AppModel) -> String {
        guard let last = app.pictures.all.last else {
            return "See the change a scale cannot show"
        }
        return "\(Copy.count(app.pictures.all.count, "picture")), last one \(Copy.ago(last.day, today: app.app.food.day))"
    }

    /// "Last one on Monday", where the count is shown beside it.
    static func last(_ app: AppModel) -> String {
        guard let last = app.pictures.all.last else {
            return note(app)
        }
        return "Last one \(Copy.ago(last.day, today: app.app.food.day))"
    }

    /// What went wrong, for the log. The full text of a file error names the picture's day and side.
    static func fault(_ error: any Error) -> String {
        let fault = error as NSError
        return "\(fault.domain) \(fault.code)"
    }

    /// "11 weeks apart"
    static func apart(_ a: LocalDay, _ b: LocalDay) -> String {
        let days = abs(b - a)
        switch days {
        case 0:
            return "On the same day"
        case 1..<14:
            return "\(Copy.count(days, "day")) apart"
        case 14..<98:
            return "\(Copy.count(days / 7, "week")) apart"
        case 98..<730:
            return "\(Copy.count(Int((Double(days) / 30.44).rounded()), "month")) apart"
        default:
            return "\(Copy.count(Int((Double(days + 1) / 365.25).rounded(.down)), "year")) apart"
        }
    }

    /// "3 Oct", with the year once it is not this one.
    static func date(_ day: LocalDay, today: LocalDay) -> String {
        day.ymd.year == today.ymd.year ? Copy.short(day) : "\(Copy.short(day)) \(day.ymd.year)"
    }
}
