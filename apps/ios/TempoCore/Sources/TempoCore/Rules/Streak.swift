/// The run of kept slots, and whether it needs saving.
public struct StreakState: Sendable, Hashable {
    public var count: Int
    public var missedLast: Bool
    public var keepBy: LocalDay?

    public init(count: Int, missedLast: Bool, keepBy: LocalDay?) {
        self.count = count
        self.missedLast = missedLast
        self.keepBy = keepBy
    }
}

/// Never miss twice: each planned day opens a slot that lasts until the next planned day.
public enum Streak {
    /// The streak as of today. `weekPlanDays` are ISO weekdays; empty uses a pattern for the goal.
    public static func state(
        today: LocalDay, weekGoal: Int, weekPlanDays: [Int], breakUntil: LocalDay?, sessionDays: [LocalDay]
    ) -> StreakState {
        let sessions = Set(sessionDays.map(\.number))
        guard let first = sessionDays.min() else {
            return StreakState(count: 0, missedLast: false, keepBy: nil)
        }
        // A repeated or impossible weekday would count one miss twice.
        let chosen = Set(weekPlanDays).filter { (1...7).contains($0) }.sorted()
        let planned = chosen.isEmpty ? defaultDays(weekGoal) : chosen

        // Empty slots inside a break are excused, from the day after the last session before it ends.
        var pause: ClosedRange<Int>?
        if let breakUntil, let lastBefore = sessions.filter({ $0 <= breakUntil.number }).max(), lastBefore < breakUntil.number {
            pause = (lastBefore + 1)...breakUntil.number
        }

        var count = 0
        var missesInRow = 0
        var lastClosedMissed = false
        var openEnd: LocalDay?
        var openKept = false

        // Start a week early: a slot holding the first session may have opened the week before.
        var week = first.weekStart + -7
        walk: while week <= today + 14 {
            for weekday in planned {
                let start = week + (weekday - 1)
                let end = slotEnd(start, planned)
                if end < first {
                    continue
                }
                let kept = start <= end && (start.number...end.number).contains { sessions.contains($0) }
                let excused = !kept && pause.map { end.number >= $0.lowerBound && start.number <= $0.upperBound } == true
                if !excused {
                    if end >= today {
                        openEnd = end
                        openKept = kept
                        if kept {
                            count += 1
                        }
                        break walk
                    }
                    if kept {
                        count += 1
                        missesInRow = 0
                        lastClosedMissed = false
                    } else {
                        missesInRow += 1
                        if missesInRow >= 2 {
                            count = 0
                            missesInRow = 0
                        }
                        lastClosedMissed = true
                    }
                } else if end >= today {
                    break walk
                }
            }
            week = week + 7
        }

        // After two misses there is no run left to keep, so nothing to warn about.
        let missedLast = lastClosedMissed && openEnd != nil && !openKept && count > 0
        return StreakState(count: count, missedLast: missedLast, keepBy: missedLast ? openEnd : nil)
    }

    private static func defaultDays(_ goal: Int) -> [Int] {
        switch min(max(goal, 1), 7) {
        case 1: [1]
        case 2: [1, 4]
        case 3: [1, 3, 5]
        case 4: [1, 2, 4, 5]
        case let days: Array(1...days)
        }
    }

    /// The day before the next planned weekday.
    private static func slotEnd(_ start: LocalDay, _ planned: [Int]) -> LocalDay {
        let weekday = start.weekday
        let next = planned.first { $0 > weekday } ?? planned[0]
        let days = next > weekday ? next - weekday : 7 - weekday + next
        return start + (days - 1)
    }
}
