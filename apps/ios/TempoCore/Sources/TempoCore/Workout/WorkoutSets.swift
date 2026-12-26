import Foundation

extension WeightUnit {
    /// A kg weight step as a step of this unit: pounds go by the nearest 2.5, never less than 2.5.
    public func step(fromKg: Double) -> Double {
        switch self {
        case .kg: fromKg
        case .lb: max(2.5, (fromKg / 0.45359237 / 2.5).rounded() * 2.5)
        }
    }

    /// The most a set can weigh, typed or stepped: 500 kg, as this unit's largest quarter within it.
    public var maxTyped: Double {
        switch self {
        case .kg: 500
        case .lb: (500 / 0.45359237 * 4).rounded(.down) / 4
        }
    }
}

extension DraftSet {
    /// The weight as the person sees it: what they typed in this unit, or the kilos turned into it.
    public func shown(in unit: WeightUnit) -> Double {
        entered.flatMap { $0.unit == unit ? $0.value : nil } ?? unit.fromKg(weightKg)
    }

    /// Moves the set onto the machine. A weight the machine has stays, so fitting twice changes nothing.
    mutating func fit(_ machine: Machine, fact: MoveFacts, quiet: Bool) {
        let near = machine.nearest(toKg: weightKg)
        let stop = machine.has(near, kg: weightKg) ? near : fact.stop(on: machine, for: weightKg, quiet: quiet)
        weightKg = machine.kg(stop)
        entered = machine.entered(stop)
    }
}

extension OpenWorkout {
    private static let maxSetsPerBlock = 20

    /// Steps an open set's weight by the number the person sees in their unit.
    public mutating func adjustWeight(_ at: SetPosition, by steps: Int, unit: WeightUnit, facts: [String: MoveFacts]) {
        guard steps != 0, exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at) else {
            return
        }
        if let machine = facts[blocks[at.block].exercise]?.machine {
            let weight = blocks[at.block].sets[at.set].weightKg
            let stop = machine.stop(fromKg: weight, by: steps)
            // A typed weight outside the stack stays put when the tap points farther away from it.
            if (steps > 0 && machine.kg(stop) < weight)
                || (steps < 0 && machine.kg(stop) > weight) {
                return
            }
            setStop(at, stop, machine: machine)
        } else if let step = weightStep(at, unit: unit, facts: facts) {
            dialWeight(at, to: blocks[at.block].sets[at.set].shown(in: unit) + Double(steps) * step, unit: unit, facts: facts)
        }
    }

    /// The weight step of a set's move, in the person's unit.
    public func weightStep(_ at: SetPosition, unit: WeightUnit, facts: [String: MoveFacts]) -> Double? {
        guard exists(at), let fact = facts[blocks[at.block].exercise] else {
            return nil
        }
        return unit.step(fromKg: Defaults.weightStepKg(fact.move, override: fact.stepKg))
    }

    /// Puts an open set on a stop of the weight dial. Unlike a typed weight it is not rounded to a quarter:
    /// a kg step can be finer (0.125).
    public mutating func dialWeight(_ at: SetPosition, to value: Double, unit: WeightUnit, facts: [String: MoveFacts] = [:]) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at), value.isFinite else {
            return
        }
        if let machine = facts[blocks[at.block].exercise]?.machine {
            let stops = machine.stops
            let exact = stops.first { machine.shown($0, in: unit) == value }
            let closest = stops.min { abs(machine.shown($0, in: unit) - value) < abs(machine.shown($1, in: unit) - value) }
            guard let stop = exact ?? closest, abs(machine.shown(stop, in: unit) - value) < 0.000_5 else {
                dialUnlistedWeight(at, to: value, unit: unit)
                return
            }
            // Several very fine settings can share a displayed number. Keep the current setting if it already shows it.
            let currentKg = blocks[at.block].sets[at.set].weightKg
            let current = machine.nearest(toKg: currentKg)
            let keep = abs(machine.kg(current) - currentKg) <= Machine.toleranceKg
                && machine.shown(current, in: unit) == machine.shown(stop, in: unit)
            let changed = abs(blocks[at.block].sets[at.set].shown(in: unit) - value) >= 0.000_5
            setStop(at, keep ? current : stop, machine: machine, changed: changed)
            return
        }
        dialUnlistedWeight(at, to: value, unit: unit)
    }

    private mutating func dialUnlistedWeight(_ at: SetPosition, to value: Double, unit: WeightUnit) {
        let value = min(max(value, 0), unit.maxTyped)
        guard value != blocks[at.block].sets[at.set].shown(in: unit) else {
            return
        }
        let entered = unit == .lb ? EnteredWeight(value: value, unit: unit) : nil
        change(at) {
            $0.weightKg = entered?.kg ?? unit.toKg(value)
            $0.entered = entered
        }
    }

    private mutating func setStop(_ at: SetPosition, _ stop: Double, machine: Machine, changed: Bool = false) {
        let kg = machine.kg(stop)
        let entered = machine.entered(stop)
        let set = blocks[at.block].sets[at.set]
        let stops = machine.stops
        let current = stops.firstIndex(of: machine.nearest(toKg: set.weightKg))
        let destination = stops.firstIndex(of: stop)
        guard changed || current != destination || abs(set.weightKg - kg) > Machine.toleranceKg || set.entered != entered else {
            // Normalize conversion rounding even when this is already the same setting.
            blocks[at.block].sets[at.set].weightKg = kg
            blocks[at.block].sets[at.set].entered = entered
            return
        }
        change(at) {
            $0.weightKg = kg
            $0.entered = entered
        }
    }

    /// Fits untouched open sets to the machine without marking them edited. Done and held sets stay as they are.
    public mutating func fit(_ exercise: String, facts: [String: MoveFacts]) {
        guard let fact = facts[exercise], let machine = fact.machine else {
            return
        }
        for block in blocks.indices where blocks[block].exercise == exercise {
            var hand: DraftSet?
            for set in blocks[block].sets.indices {
                let at = SetPosition(block: block, set: set)
                let draft = blocks[block].sets[set]
                if draft.edited {
                    hand = draft
                }
                // Older saved drafts have no marker; recover copies while their original set is still present.
                let legacyCopy = draft.followsHand == nil && (hand.map {
                    abs($0.weightKg - draft.weightKg) <= Machine.toleranceKg && $0.entered == draft.entered && $0.reps == draft.reps
                } ?? false)
                if !draft.edited && !draft.isDone && !isHeld(at) && draft.weightKg > 0 {
                    if legacyCopy {
                        blocks[block].sets[set].followsHand = true
                    } else if draft.followsHand != true {
                        blocks[block].sets[set].fit(machine, fact: fact, quiet: quiet)
                    }
                }
            }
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
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at), typed.isFinite else {
            return
        }
        let value = min(max(WeightUnit.rounded(typed), 0), unit.maxTyped)
        let entered = EnteredWeight(value: value, unit: unit)
        let set = blocks[at.block].sets[at.set]
        guard set.weightKg != entered.kg || (set.entered != nil && set.entered != entered) else {
            // Still their own number now, so a machine set later leaves it alone.
            blocks[at.block].sets[at.set].followsHand = true
            return
        }
        change(at) {
            $0.weightKg = entered.kg
            $0.entered = entered
        }
    }

    /// Sets an open set's reps, or a hold's seconds.
    public mutating func setReps(_ at: SetPosition, _ reps: Int, facts: [String: MoveFacts]) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at), let fact = facts[blocks[at.block].exercise] else {
            return
        }
        let value = min(max(reps, 1), fact.move.hold ? 300 : 100)
        guard value != blocks[at.block].sets[at.set].reps else {
            return
        }
        change(at) { $0.reps = value }
    }

    /// Gives an open set the exact weight and reps of an earlier one.
    public mutating func copy(_ fact: SetFact, to at: SetPosition) {
        guard exists(at), !blocks[at.block].sets[at.set].isDone, !isHeld(at) else {
            return
        }
        change(at) {
            $0.weightKg = fact.weightKg
            $0.entered = nil
            $0.reps = fact.reps
        }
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
        if last?.edited == true || last?.followsHand == true {
            blocks[block].sets[blocks[block].sets.count - 1].followsHand = true
        }
    }
}
