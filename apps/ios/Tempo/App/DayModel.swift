import Foundation
import TempoCore

/// Everything the tabs show that takes some working out, done once per snapshot and off the main thread.
struct DayModel: Sendable {
    var session: SessionPlan
    /// About how long the whole session takes.
    var minutes = 0
    var next: Next?
    var streak = StreakState(count: 0, missedLast: false, keepBy: nil)
    /// Days trained this week.
    var weekDone = 0
    /// Monday to Sunday.
    var trained = [Bool](repeating: false, count: 7)
    /// Of the last 12 weeks.
    var weeksTrained = 0
    var daysSinceLast: Int?
    /// The newest session finished today.
    var todays: SessionRow?
    var volume: [WeekVolume] = []
    var muscles: [MuscleShare] = []

    struct Next: Sendable, Hashable {
        var day: LocalDay
        var name: String
        var moves: [String]
    }

    struct WeekVolume: Sendable, Hashable, Identifiable {
        var week: LocalDay
        var kg: Double
        var sessions: Int
        var id: Int { week.number }
    }

    /// Sets for a muscle in the last four weeks.
    struct MuscleShare: Sendable, Hashable, Identifiable {
        var muscle: String
        var sets: Int
        var id: String { muscle }
    }

    static let empty = DayModel(session: SessionPlan(name: "", source: .starter, lines: []))
    static let muscleOrder = ["Legs", "Back", "Chest", "Shoulders", "Glutes", "Core", "Arms"]
    static let weeksShown = 12

    private init(session: SessionPlan) {
        self.session = session
    }

    init(_ app: Snapshot, catalogue: Catalogue, today: LocalDay) {
        session = SessionPlan.today(today, in: app, catalogue: catalogue)
        minutes = session.minutes(in: catalogue)
        next = SessionPlan.next(after: today, in: app).map { day, plan in
            Next(day: day, name: plan.name, moves: plan.items.map(\.exercise))
        }
        let weeks = app.sessions.map { WeekSession(localDay: $0.localDay, weekGoalThen: $0.weekGoalThen) }
        weekDone = Weeks.trainedThisWeek(today: today, sessions: weeks)
        weeksTrained = Weeks.weeksTrained(today: today, sessions: weeks)
        daysSinceLast = Weeks.daysSinceLast(today: today, sessions: weeks)
        todays = app.sessions.last { $0.localDay == today }
        let planned = (1...7).filter { SessionPlan.weekPlan(on: today.weekStart + ($0 - 1), in: app) != nil }
        streak = Streak.state(
            today: today, weekGoal: app.weekGoal, weekPlanDays: planned, breakUntil: app.breakUntil, sessionDays: app.sessions.map(\.localDay)
        )
        for session in app.sessions.suffix(60) where session.localDay.weekStart == today.weekStart && session.localDay <= today {
            trained[session.localDay.weekday - 1] = true
        }
        fillCharts(app, catalogue: catalogue, today: today)
    }

    private mutating func fillCharts(_ app: Snapshot, catalogue: Catalogue, today: LocalDay) {
        let first = today.weekStart + -7 * (Self.weeksShown - 1)
        var weeks = (0..<Self.weeksShown).map { WeekVolume(week: first + 7 * $0, kg: 0, sessions: 0) }
        for session in app.sessions.reversed() {
            guard session.localDay >= first else {
                break
            }
            let index = (session.localDay - first) / 7
            guard weeks.indices.contains(index) else {
                continue
            }
            weeks[index].kg += session.volumeKg
            weeks[index].sessions += 1
        }
        volume = weeks
        var perMuscle: [String: Int] = [:]
        for (slug, sets) in app.progress.sets {
            if let muscle = catalogue[slug]?.muscle {
                perMuscle[muscle, default: 0] += sets
            }
        }
        muscles = Self.muscleOrder.map { MuscleShare(muscle: $0, sets: perMuscle[$0] ?? 0) }
    }
}

extension Snapshot {
    /// The sets a session would start with for one line, exactly as the workout will prefill them.
    func prefill(_ line: PlanLine, sets: Int? = nil, move: Move, on day: LocalDay) -> [SetFact] {
        let lift = lifts[line.exercise]
        let facts = MoveFacts(
            move: move.traits, lastSets: lift?.lastSets ?? [], bestKg: lift?.record.heaviestKg, bumpKg: lift?.bumpKg,
            machine: prefs[line.exercise]?.machine
        )
        return facts.prefill(
            PlannedSets(sets: sets ?? line.sets, reps: line.reps, weightKg: line.weightKg), quiet: isQuiet(on: day)
        )
    }
}
