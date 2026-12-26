import Foundation

/// How much of the session is ticked.
public struct WorkoutProgress: Sendable, Hashable {
    public var done: Int
    public var total: Int

    /// Ticked and planned set counts.
    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }
}

extension OpenWorkout {
    /// A new live session from the kept lines; lines of unknown moves are left out.
    public static func start(
        id: String, lines: [FitLine], planId: String?, planName: String?, quiet: Bool, facts: [String: MoveFacts],
        unit: WeightUnit, now: Date, zone: TimeZone, newId: () -> String
    ) -> OpenWorkout {
        var blocks: [WorkoutBlock] = []
        for fit in lines where fit.kept {
            let line = fit.line
            guard let fact = facts[line.exercise] else {
                continue
            }
            // A weight the person typed into the plan beats history, whichever unit they typed it in.
            let item = PlannedSets(sets: fit.sets, reps: line.reps, weightKg: line.weightKg ?? line.entered?.kg)
            blocks.append(WorkoutBlock(
                id: newId(), exercise: line.exercise,
                sets: draftSets(item, fact, quiet: quiet, entered: line.entered, newId: newId)
            ))
        }
        return OpenWorkout(
            id: id, startedAt: now, timeZone: zone.identifier, planId: planId, planName: planName, quiet: quiet, blocks: blocks
        )
    }

    static func draftSets(
        _ item: PlannedSets, _ fact: MoveFacts, quiet: Bool, entered: EnteredWeight? = nil, newId: () -> String
    ) -> [DraftSet] {
        fact.prefill(item, quiet: quiet).map { set in
            // The typed value only stays while the prefill did not bump or ease the weight.
            let kept = entered.flatMap { abs($0.kg - set.weightKg) <= Machine.toleranceKg ? $0 : nil }
            let marked = fact.machine.flatMap { set.weightKg > 0 ? $0.entered($0.nearest(toKg: set.weightKg)) : nil }
            return DraftSet(id: newId(), weightKg: set.weightKg, reps: set.reps, entered: marked ?? kept)
        }
    }

    /// Done and total sets.
    public var progress: WorkoutProgress {
        var progress = WorkoutProgress(done: 0, total: 0)
        for block in blocks {
            progress.total += block.sets.count
            for set in block.sets where set.isDone {
                progress.done += 1
            }
        }
        return progress
    }

    /// The first open set in display order.
    public var nextSet: SetPosition? {
        for (b, block) in blocks.enumerated() {
            if let s = block.sets.firstIndex(where: { !$0.isDone }) {
                return SetPosition(block: b, set: s)
            }
        }
        return nil
    }

    /// Each move once, in display order.
    public var slugs: [String] {
        var seen: Set<String> = []
        return blocks.map(\.exercise).filter { seen.insert($0).inserted }
    }

    func exists(_ at: SetPosition) -> Bool {
        blocks.indices.contains(at.block) && blocks[at.block].sets.indices.contains(at.set)
    }

    func isHeld(_ at: SetPosition) -> Bool {
        hold?.block == at.block && hold?.set == at.set
    }

    /// Ticks a set, judges it for records and says what comes next. A done set is left alone.
    @discardableResult
    public mutating func tick(_ at: SetPosition, facts: [String: MoveFacts], today: LocalDay, now: Date) -> TickResult {
        guard exists(at), !blocks[at.block].sets[at.set].isDone else {
            return TickResult()
        }
        let exercise = blocks[at.block].exercise
        let fact = facts[exercise]
        var records: [RecordKind] = []
        if !quiet, let fact {
            var record = fact.record
            for block in blocks where block.exercise == exercise {
                for set in block.sets where set.isDone {
                    record.add(set.fact)
                }
            }
            records = Records.judge(blocks[at.block].sets[at.set].fact, move: fact.move, against: record)
        }
        blocks[at.block].sets[at.set].doneSeq = nextSeq
        blocks[at.block].sets[at.set].doneDay = today
        blocks[at.block].sets[at.set].doneAt = now.epochMilliseconds
        blocks[at.block].sets[at.set].records = records
        nextSeq += 1
        // An untouched prefill keeps the later sets' own numbers (last time's set 2, 3 ...).
        if blocks[at.block].sets[at.set].edited {
            propagate(from: at)
        }
        if isHeld(at) {
            hold = nil
        }
        let next = nextSet
        let rest = next == nil ? nil : fact.map { Defaults.restSeconds($0.move, override: $0.restSeconds) }
        return TickResult(records: records, restSeconds: rest, next: next)
    }

    /// Opens a done set again, keeping its rating, and judges the others afresh. A running hold carries on.
    public mutating func untick(_ at: SetPosition, facts: [String: MoveFacts]) {
        guard exists(at), blocks[at.block].sets[at.set].isDone else {
            return
        }
        blocks[at.block].sets[at.set].doneSeq = nil
        blocks[at.block].sets[at.set].doneDay = nil
        blocks[at.block].sets[at.set].doneAt = nil
        blocks[at.block].sets[at.set].records = []
        recomputeRecords(facts: facts)
    }

    /// Every done set in the order it was ticked.
    var ticked: [(exercise: String, position: SetPosition, set: DraftSet)] {
        var out: [(exercise: String, position: SetPosition, set: DraftSet)] = []
        for (b, block) in blocks.enumerated() {
            for (s, set) in block.sets.enumerated() where set.isDone {
                out.append((block.exercise, SetPosition(block: b, set: s), set))
            }
        }
        return out.sorted { ($0.set.doneSeq ?? 0) < ($1.set.doneSeq ?? 0) }
    }

    /// Judges all done sets again in tick order. A move without facts keeps what it had.
    mutating func recomputeRecords(facts: [String: MoveFacts]) {
        var seen: [String: LiftRecord] = [:]
        for (exercise, at, set) in ticked {
            guard let fact = facts[exercise] else {
                continue
            }
            var record = seen[exercise] ?? fact.record
            blocks[at.block].sets[at.set].records = quiet ? [] : Records.judge(set.fact, move: fact.move, against: record)
            record.add(set.fact)
            seen[exercise] = record
        }
    }

    /// Copies a set's numbers to the open sets after it, up to the next one the person edited or typed.
    mutating func propagate(from at: SetPosition) {
        let source = blocks[at.block].sets[at.set]
        for i in blocks[at.block].sets.indices.dropFirst(at.set + 1) {
            if blocks[at.block].sets[i].edited || blocks[at.block].sets[i].typedSame == true {
                break
            }
            if !blocks[at.block].sets[i].isDone && !isHeld(SetPosition(block: at.block, set: i)) {
                blocks[at.block].sets[i].weightKg = source.weightKg
                blocks[at.block].sets[i].reps = source.reps
                blocks[at.block].sets[i].entered = source.entered
                blocks[at.block].sets[i].followsHand = true
            }
        }
    }
}
