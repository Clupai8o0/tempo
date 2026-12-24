import TempoCore

/// Names and plain rules of the eight milestones.
extension Milestone {
    var title: String {
        switch self {
        case .first:
            return "First session"
        case .firstpr:
            return "First new best"
        case .weekgoal:
            return "Week goal hit"
        case .back:
            return "Back at it"
        case .s10:
            return "10 sessions"
        case .s25:
            return "25 sessions"
        case .tonne:
            return "Ten tonne"
        case .explorer:
            return "Explorer"
        }
    }

    var icon: String {
        switch self {
        case .first:
            return "star"
        case .firstpr:
            return "bolt"
        case .weekgoal:
            return "calendar"
        case .back:
            return "heart"
        case .s10:
            return "check"
        case .s25:
            return "trophy"
        case .tonne:
            return "weight"
        case .explorer:
            return "compass"
        }
    }

    var how: String {
        switch self {
        case .first:
            return "Finish one workout."
        case .firstpr:
            return "Beat a personal best."
        case .weekgoal:
            return "Train as many days in a week as your goal says."
        case .back:
            return "Train again after two weeks or more away."
        case .s10:
            return "Finish 10 workouts."
        case .s25:
            return "Finish 25 workouts."
        case .tonne:
            return "Move 10,000 kg in total."
        case .explorer:
            return "Try 5 different exercises."
        }
    }

    /// What is still missing, for a milestone not earned yet.
    func left(in app: Snapshot) -> String {
        switch self {
        case .first:
            return "1 session to go"
        case .firstpr:
            return "Beat a personal best"
        case .weekgoal:
            return "Train \(Copy.count(app.weekGoal, "day")) in one week"
        case .back:
            return "There if you ever need it"
        case .s10:
            return "\(max(0, 10 - app.sessions.count)) more sessions"
        case .s25:
            return "\(max(0, 25 - app.sessions.count)) more sessions"
        case .tonne:
            let total = app.sessions.reduce(0) { $0 + $1.volumeKg }
            return "\(Copy.grouped(Int(max(0, 10_000 - total).rounded(.up)))) kg to go"
        case .explorer:
            return "\(max(0, 5 - Set(app.sessions.flatMap(\.exercises)).count)) more exercises"
        }
    }
}
