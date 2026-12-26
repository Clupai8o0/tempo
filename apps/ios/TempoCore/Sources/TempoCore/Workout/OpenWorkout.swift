import Foundation

/// One planned or ticked set of the live session. Its id becomes the set row's id.
public struct DraftSet: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public var weightKg: Double
    /// Seconds for a hold.
    public var reps: Int
    public var rpe: Double?
    public var entered: EnteredWeight?
    /// True once the person changed the weight or reps, which stops it copying the set before.
    public var edited: Bool
    /// A copy of numbers changed by hand, kept even if the original set is removed. Optional for older drafts.
    var followsHand: Bool?
    /// The person typed the number it already had. It is theirs, so the set before no longer writes over it.
    var typedSame: Bool?
    /// Tick order in the session. Nil while the set is open.
    public var doneSeq: Int?
    public var doneDay: LocalDay?
    /// UTC milliseconds.
    public var doneAt: Int64?
    public var records: [RecordKind]

    public init(
        id: String, weightKg: Double, reps: Int, rpe: Double? = nil, entered: EnteredWeight? = nil, edited: Bool = false,
        doneSeq: Int? = nil, doneDay: LocalDay? = nil, doneAt: Int64? = nil, records: [RecordKind] = []
    ) {
        self.id = id
        self.weightKg = weightKg
        self.reps = reps
        self.rpe = rpe
        self.entered = entered
        self.edited = edited
        followsHand = false
        self.doneSeq = doneSeq
        self.doneDay = doneDay
        self.doneAt = doneAt
        self.records = records
    }

    public var isDone: Bool { doneSeq != nil }
    public var fact: SetFact { SetFact(weightKg: weightKg, reps: reps, rpe: rpe) }
}

/// One move of the live session with its sets. A swap after some sets are done adds a second block.
public struct WorkoutBlock: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public var exercise: String
    public var sets: [DraftSet]

    public init(id: String, exercise: String, sets: [DraftSet]) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
    }
}

/// Where a set sits in the session.
public struct SetPosition: Codable, Sendable, Hashable {
    public var block: Int
    public var set: Int

    public init(block: Int, set: Int) {
        self.block = block
        self.set = set
    }
}

/// A running hold.
public struct HoldTimer: Codable, Sendable, Hashable {
    public var block: Int
    public var set: Int
    public var targetSeconds: Int
    public var startedAt: Date

    public init(block: Int, set: Int, targetSeconds: Int, startedAt: Date) {
        self.block = block
        self.set = set
        self.targetSeconds = targetSeconds
        self.startedAt = startedAt
    }
}

/// The live session: a value. The engine's functions change it, the store saves it, the screen shows it.
public struct OpenWorkout: Codable, Sendable, Hashable, Identifiable {
    /// The session row's id.
    public let id: String
    public var startedAt: Date
    /// IANA name of the zone it started in.
    public var timeZone: String
    public var planId: String?
    public var planName: String?
    /// An easy or hurt day: sets count, records are not judged.
    public var quiet: Bool
    public var blocks: [WorkoutBlock]
    /// The next tick's order number.
    public var nextSeq: Int
    public var hold: HoldTimer?

    public init(
        id: String, startedAt: Date, timeZone: String, planId: String? = nil, planName: String? = nil, quiet: Bool = false,
        blocks: [WorkoutBlock] = [], nextSeq: Int = 1, hold: HoldTimer? = nil
    ) {
        self.id = id
        self.startedAt = startedAt
        self.timeZone = timeZone
        self.planId = planId
        self.planName = planName
        self.quiet = quiet
        self.blocks = blocks
        self.nextSeq = nextSeq
        self.hold = hold
    }
}

/// Everything a live session needs to know about one move, read once when the move joins the session.
public struct MoveFacts: Codable, Sendable, Hashable {
    public var move: MoveTraits
    /// Earlier finished sessions that were not quiet.
    public var record: LiftRecord
    /// The newest non-quiet session's sets of this move, in order.
    public var lastSets: [SetFact]
    public var bestKg: Double?
    public var bumpKg: Double?
    /// `rpe` or `easy`.
    public var bumpWhy: String?
    public var weightStepKg: Double?
    public var restSeconds: Int?
    public var machine: Machine?

    /// A machine's usual gap, or the person's chosen step when no machine is saved.
    public var stepKg: Double? { machine?.stepKg ?? weightStepKg }

    public init(
        move: MoveTraits, record: LiftRecord = LiftRecord(), lastSets: [SetFact] = [], bestKg: Double? = nil,
        bumpKg: Double? = nil, bumpWhy: String? = nil, weightStepKg: Double? = nil, restSeconds: Int? = nil,
        machine: Machine? = nil
    ) {
        self.move = move
        self.record = record
        self.lastSets = lastSets
        self.bestKg = bestKg
        self.bumpKg = bumpKg
        self.bumpWhy = bumpWhy
        self.weightStepKg = weightStepKg
        self.restSeconds = restSeconds
        self.machine = machine
    }

    /// The numbers a new workout starts with, on weights the machine has.
    public func prefill(_ item: PlannedSets, quiet: Bool) -> [SetFact] {
        // An easier day starts from last time. A whole gap up first would eat most of the ease.
        let bump = quiet && machine != nil ? nil : bumpKg
        let sets = Prefill.sets(
            move: move, item: item, lastSets: lastSets, bestKg: bestKg, nextBumpKg: bump, quietDay: quiet
        )
        guard let machine else {
            return sets
        }
        return sets.map { set in
            var set = set
            if set.weightKg > 0 {
                set.weightKg = machine.kg(stop(on: machine, for: set.weightKg, quiet: quiet))
            }
            return set
        }
    }

    /// Where a planned weight lands. A bump is worth one weight up from last time, however the gaps fall, and an easier
    /// day never rounds back to the harder side.
    func stop(on machine: Machine, for weightKg: Double, quiet: Bool) -> Double {
        if !quiet, let bumpKg, bumpKg > 0 {
            return machine.stop(fromKg: weightKg - bumpKg, by: 1)
        }
        let near = machine.nearest(toKg: weightKg)
        return quiet && !machine.has(near, kg: weightKg) ? machine.stop(fromKg: weightKg, by: move.assisted ? 1 : -1) : near
    }
}

/// What a tick did, for the screen to show. No timers or sounds happen here.
public struct TickResult: Sendable, Hashable {
    public var records: [RecordKind]
    /// Nil when nothing is left to do.
    public var restSeconds: Int?
    public var next: SetPosition?

    public init(records: [RecordKind] = [], restSeconds: Int? = nil, next: SetPosition? = nil) {
        self.records = records
        self.restSeconds = restSeconds
        self.next = next
    }
}
