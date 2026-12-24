import TempoCore

/// Which drawing goes with a move or a person.
enum Figures {
    /// A drawing for a move. With "like me" it stays with people drawn like this person where it can.
    static func art(for move: Move?, person: Person?) -> String {
        let fitting = candidates(move)
        guard person?.figures == "like-me", let mine = mine(person) else {
            return fitting[0]
        }
        return fitting.first(where: mine.contains) ?? mine[0]
    }

    static func avatar(pronouns: String?) -> String {
        switch pronouns {
        case "She/her":
            return "avatar_woman"
        case "He/him":
            return "avatar_man"
        case "They/them":
            return "avatar_nb"
        default:
            return "initials"
        }
    }

    private static func candidates(_ move: Move?) -> [String] {
        guard let move else {
            return ["squat_woman", "deadlift_man", "pushup_nb"]
        }
        if move.equipment == "Kettlebell" {
            return ["kettlebell_older", "deadlift_man", "squat_woman"]
        }
        switch move.pattern {
        case "squat", "lunge", "leg_iso", "calf":
            return ["squat_woman", "deadlift_man", "kettlebell_older"]
        case "hinge", "bridge", "carry", "power":
            return ["deadlift_man", "squat_woman", "kettlebell_older"]
        case "push_h", "fly", "extend", "core":
            return ["pushup_nb", "press_wheelchair", "squat_woman"]
        case "push_v", "raise":
            return ["press_wheelchair", "handstand_nb", "pushup_nb"]
        case "pull_v":
            return ["pullup_woman", "bandrow_wheelchair", "deadlift_man"]
        case "pull_h", "curl":
            return ["bandrow_wheelchair", "pullup_woman", "deadlift_man"]
        case "stretch":
            return ["stretch_older", "handstand_nb", "pushup_nb"]
        default:
            return ["kettlebell_older", "squat_woman", "deadlift_man"]
        }
    }

    private static func mine(_ person: Person?) -> [String]? {
        guard let person else {
            return nil
        }
        if person.kit.contains("Seated setup") {
            return ["press_wheelchair", "bandrow_wheelchair"]
        }
        switch person.avatar == "initials" ? avatar(pronouns: person.pronouns) : person.avatar {
        case "avatar_woman":
            return ["squat_woman", "pullup_woman"]
        case "avatar_man":
            return ["deadlift_man"]
        case "avatar_nb":
            return ["pushup_nb", "handstand_nb"]
        case "avatar_older":
            return ["kettlebell_older", "stretch_older"]
        default:
            return nil
        }
    }
}
