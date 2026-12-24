import Foundation
@testable import TempoCore

/// Shared setup for the engine tests, mirroring the Android tests' catalogue entries.
enum Lab {
    static let today = LocalDay("2026-11-28")!
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let zone = TimeZone(identifier: "UTC")!

    static func traits(_ slug: String) -> MoveTraits {
        switch slug {
        case "squat": MoveTraits(slug: slug, equipment: "Barbell", baseKg: 60, reps: 5)
        case "bench": MoveTraits(slug: slug, equipment: "Barbell", baseKg: 40, reps: 8)
        case "deadlift": MoveTraits(slug: slug, equipment: "Barbell", baseKg: 80, reps: 5)
        case "rdl": MoveTraits(slug: slug, equipment: "Barbell", baseKg: 50, reps: 8)
        case "pushup": MoveTraits(slug: slug, equipment: "Bodyweight", baseKg: 0, reps: 10)
        case "plank": MoveTraits(slug: slug, equipment: "Bodyweight", baseKg: 0, reps: 45, hold: true)
        case "apullup": MoveTraits(slug: slug, equipment: "Machine", baseKg: 30, reps: 8, assisted: true)
        case "curl": MoveTraits(slug: slug, equipment: "Dumbbell", baseKg: 10, reps: 10)
        default: MoveTraits(slug: slug, equipment: "Barbell", baseKg: 20, reps: 8)
        }
    }

    static func fact(_ slug: String, history: [SetFact] = []) -> MoveFacts {
        MoveFacts(move: traits(slug), record: LiftRecord(sets: history), lastSets: history)
    }

    static func facts(_ slugs: [String] = ["squat", "bench", "deadlift", "rdl", "pushup", "plank", "apullup", "curl"]) -> [String: MoveFacts] {
        Dictionary(uniqueKeysWithValues: slugs.map { ($0, fact($0)) })
    }

    /// Facts for every move, with these earlier sets for some.
    static func facts(history: [String: [SetFact]]) -> [String: MoveFacts] {
        var out = facts()
        for (slug, sets) in history {
            out[slug] = fact(slug, history: sets)
        }
        return out
    }

    static func line(_ slug: String, _ sets: Int = 3, reps: Int? = nil, kg: Double? = nil, entered: EnteredWeight? = nil, kept: Bool = true) -> FitLine {
        FitLine(line: PlanLine(id: "l-\(slug)", exercise: slug, sets: sets, reps: reps, weightKg: kg, entered: entered), sets: sets, kept: kept)
    }

    final class Ids {
        private var n = 0

        func next() -> String {
            n += 1
            return "id\(n)"
        }
    }

    static func start(
        _ lines: [FitLine] = [line("squat")], facts: [String: MoveFacts] = facts(), quiet: Bool = false, planName: String? = nil
    ) -> OpenWorkout {
        let ids = Ids()
        return OpenWorkout.start(
            id: "w", lines: lines, planId: nil, planName: planName, quiet: quiet, facts: facts, unit: .kg, now: now, zone: zone,
            newId: ids.next
        )
    }

    /// A workout with exactly these sets in one block.
    static func workout(_ sets: [DraftSet], exercise: String = "squat") -> OpenWorkout {
        var w = start([line(exercise, 1)])
        w.blocks = [WorkoutBlock(id: "b", exercise: exercise, sets: sets)]
        w.nextSeq = (sets.compactMap(\.doneSeq).max() ?? 0) + 1
        return w
    }

    static func set(_ kg: Double = 0, _ reps: Int = 5, rpe: Double? = nil, edited: Bool = false, done: Int? = nil) -> DraftSet {
        DraftSet(id: UUID().uuidString, weightKg: kg, reps: reps, rpe: rpe, edited: edited, doneSeq: done)
    }

    static func at(_ block: Int, _ set: Int) -> SetPosition {
        SetPosition(block: block, set: set)
    }

    static func row(
        _ id: String, _ day: String, plan: String?, _ exercises: [String], volume: Double = 0, sets: Int = 0, reps: Int = 0
    ) -> SessionRow {
        SessionRow(
            id: id, localDay: LocalDay(day)!, localHour: 10, minutes: 30, weekGoalThen: 3, planName: plan, exercises: exercises,
            sets: sets, reps: reps, volumeKg: volume, records: 0
        )
    }
}

extension OpenWorkout {
    /// Ticks with the lab's facts and clock.
    @discardableResult
    mutating func tickLab(_ block: Int, _ set: Int, _ facts: [String: MoveFacts] = Lab.facts()) -> TickResult {
        tick(Lab.at(block, set), facts: facts, today: Lab.today, now: Lab.now)
    }

    @discardableResult
    mutating func logLab(_ block: Int, _ sets: [SetFact], _ facts: [String: MoveFacts] = Lab.facts(), unit: WeightUnit = .kg) -> TickResult {
        let ids = Lab.Ids()
        return logShorthand(block: block, sets: sets, unit: unit, facts: facts, today: Lab.today, now: Lab.now) { "new-\(block)-\(ids.next())" }
    }

    func summaryLab(_ facts: [String: MoveFacts] = Lab.facts(), earlier: [SessionRow] = [], after: TimeInterval = 60) -> SessionSummary {
        SessionSummary.make(self, facts: facts, earlier: earlier, endedAt: Lab.now.addingTimeInterval(after))
    }

    func column<T>(_ block: Int, _ key: (DraftSet) -> T) -> [T] {
        blocks[block].sets.map(key)
    }
}
