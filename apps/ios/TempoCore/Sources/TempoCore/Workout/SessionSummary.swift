import Foundation

/// A new best made in the session.
public struct SummaryBest: Sendable, Hashable {
    public var exercise: String
    public var kind: RecordKind
    public var fact: SetFact

    /// One record of one set.
    public init(exercise: String, kind: RecordKind, fact: SetFact) {
        self.exercise = exercise
        self.kind = kind
        self.fact = fact
    }
}

/// How this session differs from an earlier one: new minus old.
public struct SummaryComparison: Sendable, Hashable {
    public var localDay: LocalDay
    public var planName: String?
    public var volumeKg: Double
    public var sets: Int
    public var reps: Int

    /// The earlier session's day and plan, with the differences.
    public init(localDay: LocalDay, planName: String?, volumeKg: Double, sets: Int, reps: Int) {
        self.localDay = localDay
        self.planName = planName
        self.volumeKg = volumeKg
        self.sets = sets
        self.reps = reps
    }
}

/// The one number the finish page leads with.
public enum SummaryHero: Sendable, Hashable {
    case best(exercise: String, weightKg: Double, upKg: Double?)
    case volume(kg: Double)
    case reps(Int)
    case seconds(Int)
}

/// A heavier weight suggested for next time.
public struct NextTime: Sendable, Hashable {
    public var exercise: String
    public var kg: Double
    /// `rpe` or `easy`.
    public var why: String
    /// The highest rating of the heaviest sets, when the rating earned the bump.
    public var topRpe: Double?

    /// The step to add to one move, and why.
    public init(exercise: String, kg: Double, why: String, topRpe: Double? = nil) {
        self.exercise = exercise
        self.kg = kg
        self.why = why
        self.topRpe = topRpe
    }
}

/// Everything the finish page shows.
public struct SessionSummary: Sendable, Hashable {
    public var sessionId: String
    public var planName: String?
    public var startedAt: Date
    public var minutes: Int
    public var sets: Int
    /// Hold seconds are not reps.
    public var reps: Int
    public var holdSeconds: Int
    public var volumeKg: Double
    public var hero: SummaryHero
    /// In tick order.
    public var bests: [SummaryBest]
    public var comparison: SummaryComparison?
    /// To one decimal; nil when nothing was rated.
    public var averageRpe: Double?
    public var ratedSets: Int
    /// In tick order, each once.
    public var exercises: [String]
    public var quiet: Bool

    /// Reads the ticked sets and picks the earlier session to compare with.
    public static func make(
        _ workout: OpenWorkout, facts: [String: MoveFacts], earlier sessions: [SessionRow], endedAt: Date
    ) -> SessionSummary {
        let done = workout.ticked
        var reps = 0
        var holdSeconds = 0
        var volume = 0.0
        var records: [String: LiftRecord] = [:]
        var bests: [SummaryBest] = []
        var top: (exercise: String, weightKg: Double, previous: Double)?
        var exercises: [String] = []
        var ratings: [Double] = []
        for (exercise, _, set) in done {
            if !exercises.contains(exercise) {
                exercises.append(exercise)
            }
            if let rpe = set.rpe {
                ratings.append(rpe)
            }
            guard let fact = facts[exercise] else {
                reps += set.reps
                continue
            }
            if fact.move.hold {
                holdSeconds += set.reps
            } else {
                reps += set.reps
            }
            volume += Volume.kg(set.fact, move: fact.move)
            var record = records[exercise] ?? fact.record
            if !workout.quiet {
                let kinds = Records.judge(set.fact, move: fact.move, against: record)
                bests += kinds.map { SummaryBest(exercise: exercise, kind: $0, fact: set.fact) }
                if kinds.first == .weight && set.weightKg > (top?.weightKg ?? 0) {
                    // The gain is over the best from before today; a first session compares with its own earlier sets.
                    let before = fact.record.heaviestKg > 0 ? fact.record.heaviestKg : record.heaviestKg
                    top = (exercise, set.weightKg, before)
                }
            }
            record.add(set.fact)
            records[exercise] = record
        }

        let hero: SummaryHero
        if let top {
            let up = top.previous > 0 ? ((top.weightKg - top.previous) * 1000).rounded() / 1000 : nil
            hero = .best(exercise: top.exercise, weightKg: top.weightKg, upKg: up)
        } else if volume > 0 {
            hero = .volume(kg: volume)
        } else if reps == 0 && holdSeconds > 0 {
            hero = .seconds(holdSeconds)
        } else {
            hero = .reps(reps)
        }

        let zone = TimeZone(identifier: workout.timeZone) ?? .gmt
        let today = LocalDay(endedAt, in: zone)
        let past = sessions.enumerated()
            .filter { $0.element.id != workout.id && $0.element.localDay <= today }
            .sorted { ($0.element.localDay.number, $0.offset) < ($1.element.localDay.number, $1.offset) }
            .map(\.element)
        let samePlan = past.last { workout.planName != nil && $0.planName == workout.planName }
        let last = samePlan ?? past.last { session in
            !exercises.isEmpty && exercises.filter(session.exercises.contains).count * 2 >= exercises.count
        }
        let comparison = last.map {
            SummaryComparison(
                localDay: $0.localDay, planName: $0.planName, volumeKg: volume - $0.volumeKg,
                sets: done.count - $0.sets, reps: reps - $0.reps
            )
        }

        let average = ratings.isEmpty ? nil : (ratings.reduce(0, +) / Double(ratings.count) * 10).rounded() / 10
        let minutes = max(1, Int((endedAt.timeIntervalSince(workout.startedAt) / 60).rounded()))
        return SessionSummary(
            sessionId: workout.id, planName: workout.planName, startedAt: workout.startedAt, minutes: minutes,
            sets: done.count, reps: reps, holdSeconds: holdSeconds, volumeKg: volume, hero: hero, bests: bests,
            comparison: comparison, averageRpe: average, ratedSets: ratings.count, exercises: exercises, quiet: workout.quiet
        )
    }
}

extension OpenWorkout {
    /// The weight bumps to save for next time, in workout order. A quiet session gives none.
    public func nextTime(feel: String?, facts: [String: MoveFacts]) -> [NextTime] {
        if quiet {
            return []
        }
        let finished = blocks.map { BumpBlock(exercise: $0.exercise, sets: $0.sets.filter(\.isDone).map(\.fact)) }
        let moves = facts.mapValues(\.move)
        let bumps = Bumps.next(
            feel: feel ?? "", moves: moves, weightSteps: facts.compactMapValues(\.weightStepKg), blocks: finished
        )
        // The same pick as Bumps: the first of the heaviest sets in block order.
        var heaviest: (exercise: String, weightKg: Double)?
        for block in finished where moves[block.exercise]?.isLoaded == true {
            for set in block.sets where heaviest.map({ set.weightKg > $0.weightKg }) ?? true {
                heaviest = (block.exercise, set.weightKg)
            }
        }
        return slugs.compactMap { slug in
            guard let kg = bumps[slug] else {
                return nil
            }
            if feel == "Easy" && slug == heaviest?.exercise {
                return NextTime(exercise: slug, kg: kg, why: "easy")
            }
            let sets = finished.filter { $0.exercise == slug }.flatMap(\.sets)
            let weight = sets.map(\.weightKg).max()
            return NextTime(exercise: slug, kg: kg, why: "rpe", topRpe: sets.filter { $0.weightKg == weight }.compactMap(\.rpe).max())
        }
    }
}
