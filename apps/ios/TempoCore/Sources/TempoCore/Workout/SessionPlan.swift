import Foundation

/// The session a day offers, worked out from the app's state: the week's plan, else the default one, else the
/// starter, then today's injury and extra moves on top. Home, the preview and the workout all read this one answer.
public struct SessionPlan: Sendable, Hashable {
    public enum Source: Sendable, Hashable {
        /// Set on this weekday in the week plan.
        case week
        /// The person's default plan, on a day the week leaves open.
        case usual
        /// Picked from the goal and the equipment, because there is no plan yet.
        case starter
    }

    public var planId: String?
    public var name: String
    public var source: Source
    /// The week has plans, and none of them is on this day.
    public var isRestDay: Bool
    public var lines: [PlanLine]
    /// What an injury changed, in plan order. Empty when nothing hurts.
    public var changes: [HurtChange]

    public init(planId: String? = nil, name: String, source: Source, isRestDay: Bool = false, lines: [PlanLine], changes: [HurtChange] = []) {
        self.planId = planId
        self.name = name
        self.source = source
        self.isRestDay = isRestDay
        self.lines = lines
        self.changes = changes
    }
}

extension SessionPlan {
    /// The plan for `today`. Moves that no longer exist are left out.
    public static func today(_ today: LocalDay, in app: Snapshot, catalogue: Catalogue) -> SessionPlan {
        var plan = base(on: today, in: app, catalogue: catalogue)
        plan.lines.removeAll { catalogue[$0.exercise] == nil }
        if let hurt = app.hurt, today <= hurt.untilDay {
            plan.adjust(for: hurt.area, kit: app.person?.kit ?? [], catalogue: catalogue)
        }
        for slug in app.day.extraMoves where catalogue[slug] != nil && !plan.lines.contains(where: { $0.exercise == slug }) {
            plan.lines.append(PlanLine(id: "extra-\(slug)", exercise: slug))
        }
        return plan
    }

    /// The next day in the coming week that has a plan on it, after `today`.
    public static func next(after today: LocalDay, in app: Snapshot) -> (day: LocalDay, plan: Plan)? {
        for offset in 1...7 {
            let day = today + offset
            if let plan = weekPlan(on: day, in: app) {
                return (day, plan)
            }
        }
        return nil
    }

    /// The plan the week puts on a day. An empty plan counts as none.
    public static func weekPlan(on day: LocalDay, in app: Snapshot) -> Plan? {
        guard let id = app.week[day.weekday] else {
            return nil
        }
        return app.plans.first { $0.id == id && !$0.items.isEmpty }
    }

    private static func base(on day: LocalDay, in app: Snapshot, catalogue: Catalogue) -> SessionPlan {
        if let plan = weekPlan(on: day, in: app) {
            return SessionPlan(planId: plan.id, name: plan.name, source: .week, lines: plan.items)
        }
        let resting = (1...7).contains { weekPlan(on: LocalDay(number: day.weekStart.number + $0 - 1), in: app) != nil }
        if let id = app.person?.defaultPlanId, let plan = app.plans.first(where: { $0.id == id && !$0.items.isEmpty }) {
            return SessionPlan(planId: plan.id, name: plan.name, source: .usual, isRestDay: resting, lines: plan.items)
        }
        let starter = Picks.starterPlan(goal: app.person?.trainGoal ?? "", kit: app.person?.kit ?? [], in: catalogue)
        let lines = starter.items.map { PlanLine(id: "starter-\($0.slug)", exercise: $0.slug, sets: $0.sets) }
        return SessionPlan(name: starter.name, source: .starter, isRestDay: resting, lines: lines)
    }

    private mutating func adjust(for area: String, kit: [String], catalogue: Catalogue) {
        let result = Picks.hurt(items: lines.map { PickItem(slug: $0.exercise, sets: $0.sets) }, area: area, kit: kit, in: catalogue)
        let old = lines
        changes = result.changes
        lines = result.items.map { item in
            // A kept move keeps its own reps and weight. A stand-in starts from its own history instead.
            old.first { $0.exercise == item.slug } ?? PlanLine(id: "hurt-\(item.slug)", exercise: item.slug, sets: item.sets)
        }
    }
}

/// One line of a session trimmed to the time there is.
public struct FitLine: Sendable, Hashable, Identifiable {
    public var line: PlanLine
    /// Sets to do today, at most the planned number.
    public var sets: Int
    public var kept: Bool

    public init(line: PlanLine, sets: Int, kept: Bool) {
        self.line = line
        self.sets = sets
        self.kept = kept
    }

    public var id: String { line.id }
}

extension SessionPlan {
    /// A rough length: three minutes a set (two for a hold) and two to set the move up.
    public static func minutes(sets: Int, hold: Bool) -> Int {
        sets * (hold ? 2 : 3) + 2
    }

    public func minutes(in catalogue: Catalogue) -> Int {
        lines.reduce(0) { $0 + Self.minutes(sets: $1.sets, hold: catalogue[$1.exercise]?.hold ?? false) }
    }

    /// Trims the plan to `budget` minutes. The first two moves always stay; a later one goes when it does not fit,
    /// then the longest moves drop sets, but never below two.
    public func fitting(minutes budget: Int, in catalogue: Catalogue) -> [FitLine] {
        func cost(_ row: FitLine) -> Int {
            Self.minutes(sets: row.sets, hold: catalogue[row.line.exercise]?.hold ?? false)
        }
        var used = 0
        var rows = lines.enumerated().map { index, line in
            var row = FitLine(line: line, sets: line.sets, kept: true)
            if index < 2 || used + cost(row) <= budget {
                used += cost(row)
            } else {
                row.kept = false
            }
            return row
        }
        while used > budget {
            guard let index = rows.indices.filter({ rows[$0].kept && rows[$0].sets > 2 }).max(by: { (rows[$0].sets, $0) < (rows[$1].sets, $1) }) else {
                break
            }
            used -= cost(rows[index])
            rows[index].sets -= 1
            used += cost(rows[index])
        }
        return rows
    }
}

extension Snapshot {
    /// An easy or hurt day: lighter prefills, and records are not judged.
    public func isQuiet(on day: LocalDay) -> Bool {
        self.day.easy || hurt.map { day <= $0.untilDay } ?? false
    }

    public func isOnBreak(on day: LocalDay) -> Bool {
        breakUntil.map { day <= $0 } ?? false
    }
}
