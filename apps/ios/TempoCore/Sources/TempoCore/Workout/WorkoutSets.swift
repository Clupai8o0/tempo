import Foundation

extension WeightUnit {
    /// A kg weight step as a step of this unit: pounds go by the nearest 2.5, never less than 2.5.
    public func step(fromKg: Double) -> Double {
        switch self {
        case .kg: fromKg
        case .lb: max(2.5, (fromKg / 0.45359237 / 2.5).rounded() * 2.5)
        }
    }
}

extension OpenWorkout {
    /// The most a set can weigh, typed or stepped.
    private static let maxKg = 500.0
    private static let maxSetsPerBlock = 20

    /// The largest value of a unit, on the quarter, that stays within the limit.
    private static func maxTyped(_ unit: WeightUnit) -> Double {
        switch unit {
        case .kg: maxKg
        case .lb: (maxKg / 0.45359237 * 4).rounded(.down) / 4
        }
    }

    /// Steps an open set's weight by the number the person sees in their unit.
    public mutating func adjustWeight(_ at: SetPosition, by steps: Int, unit: WeightUnit, facts: [String: MoveFacts]) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at), let fact = facts[blocks[at.block].exercise] else {
            return
        }
        let set = blocks[at.block].sets[at.set]
        let shown = set.entered.flatMap { $0.unit == unit ? $0.value : nil } ?? unit.fromKg(set.weightKg)
        let step = unit.step(fromKg: Defaults.weightStepKg(fact.move, override: fact.weightStepKg))
        let value = min(max(shown + Double(steps) * step, 0), Self.maxTyped(unit))
        guard steps != 0, value != shown else {
            return
        }
        // A kg step keeps finer overrides (0.125) that an entered weight would round away.
        let entered = unit == .lb ? EnteredWeight(value: value, unit: unit) : nil
        change(at) {
            $0.weightKg = entered?.kg ?? unit.toKg(value)
            $0.entered = entered
        }
    }

    /// Steps an open set's reps by one, or a hold by 5 seconds.
    public mutating func adjustReps(_ at: SetPosition, by steps: Int, facts: [String: MoveFacts]) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at), let fact = facts[blocks[at.block].exercise] else {
            return
        }
        let reps = blocks[at.block].sets[at.set].reps
        let value = fact.move.hold ? min(max(reps + steps * 5, 5), 300) : min(max(reps + steps, 1), 100)
        guard steps != 0, value != reps else {
            return
        }
        change(at) { $0.reps = value }
    }

    /// Sets an open set's weight as typed.
    public mutating func setWeight(_ at: SetPosition, typed: Double, unit: WeightUnit) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, typed.isFinite else {
            return
        }
        let value = min(max(WeightUnit.rounded(typed), 0), Self.maxTyped(unit))
        let entered = EnteredWeight(value: value, unit: unit)
        let set = blocks[at.block].sets[at.set]
        guard set.weightKg != entered.kg || (set.entered != nil && set.entered != entered) else {
            return
        }
        change(at) {
            $0.weightKg = entered.kg
            $0.entered = entered
        }
    }

    /// Sets an open set's reps, or a hold's seconds.
    public mutating func setReps(_ at: SetPosition, _ reps: Int, facts: [String: MoveFacts]) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, let fact = facts[blocks[at.block].exercise] else {
            return
        }
        let value = min(max(reps, 1), fact.move.hold ? 300 : 100)
        guard value != blocks[at.block].sets[at.set].reps else {
            return
        }
        change(at) { $0.reps = value }
    }

    /// Rates a set, done or open. Nil or a value that is not a number clears it.
    public mutating func setRpe(_ at: SetPosition, _ rpe: Double?) {
        guard exists(at) else {
            return
        }
        blocks[at.block].sets[at.set].rpe = rpe.flatMap { $0.isFinite ? Rpe.snap($0) : nil }
    }

    /// Ticks what quick entry read into a block's open sets, adding sets when it runs out.
    @discardableResult
    public mutating func logShorthand(
        block: Int, sets: [SetFact], unit: WeightUnit, facts: [String: MoveFacts], today: LocalDay, now: Date, newId: () -> String
    ) -> TickResult {
        var result = TickResult()
        guard blocks.indices.contains(block) else {
            return result
        }
        var records: [RecordKind] = []
        for fact in sets {
            var index = blocks[block].sets.firstIndex { !$0.isDone }
            if index == nil {
                blocks[block].sets.append(DraftSet(id: newId(), weightKg: 0, reps: 1))
                index = blocks[block].sets.count - 1
            }
            guard let index else {
                continue
            }
            // Quick entry hands over the number as typed, in the person's unit.
            let entered = EnteredWeight(value: fact.weightKg, unit: unit)
            blocks[block].sets[index].weightKg = entered.kg
            blocks[block].sets[index].entered = entered.value > 0 ? entered : nil
            blocks[block].sets[index].reps = fact.reps
            blocks[block].sets[index].rpe = fact.rpe.flatMap { $0.isFinite ? Rpe.snap($0) : nil }
            blocks[block].sets[index].edited = true
            result = tick(SetPosition(block: block, set: index), facts: facts, today: today, now: now)
            for kind in result.records where !records.contains(kind) {
                records.append(kind)
            }
        }
        result.records = records
        return result
    }

    /// Changes an open set by hand: it stops following the set before and leads the ones after.
    private mutating func change(_ at: SetPosition, _ body: (inout DraftSet) -> Void) {
        body(&blocks[at.block].sets[at.set])
        blocks[at.block].sets[at.set].edited = true
        propagate(from: at)
    }

    /// Adds an open copy of a block's last set.
    public mutating func addSet(block: Int, newId: () -> String) {
        guard blocks.indices.contains(block), blocks[block].sets.count < Self.maxSetsPerBlock else {
            return
        }
        let last = blocks[block].sets.last
        blocks[block].sets.append(DraftSet(
            id: newId(), weightKg: last?.weightKg ?? 0, reps: last?.reps ?? 1, entered: last?.entered
        ))
    }
}
