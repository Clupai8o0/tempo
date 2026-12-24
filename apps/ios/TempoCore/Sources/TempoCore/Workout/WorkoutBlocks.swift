import Foundation

extension OpenWorkout {
    /// Removes a set; removing a block's last set removes the block.
    public mutating func removeSet(_ at: SetPosition, facts: [String: MoveFacts]) {
        guard exists(at) else {
            return
        }
        if blocks[at.block].sets.count == 1 {
            removeMove(block: at.block, facts: facts)
            return
        }
        blocks[at.block].sets.remove(at: at.set)
        if let running = hold, running.block == at.block {
            if running.set == at.set {
                hold = nil
            } else if running.set > at.set {
                hold?.set -= 1
            }
        }
        recomputeRecords(facts: facts)
    }

    /// Removes a block and everything ticked in it.
    public mutating func removeMove(block: Int, facts: [String: MoveFacts]) {
        guard blocks.indices.contains(block) else {
            return
        }
        blocks.remove(at: block)
        if let running = hold {
            if running.block == block {
                hold = nil
            } else if running.block > block {
                hold?.block -= 1
            }
        }
        recomputeRecords(facts: facts)
    }

    /// Changes a block's move. Ticked sets stay, and the open ones move to a new block after it.
    public mutating func swap(block: Int, to slug: String, facts: [String: MoveFacts], newId: () -> String) {
        guard blocks.indices.contains(block), blocks[block].exercise != slug, let fact = facts[slug] else {
            return
        }
        let done = blocks[block].sets.filter(\.isDone)
        let open = blocks[block].sets.count - done.count
        let count = done.isEmpty ? open : max(open, 1)
        let fresh = WorkoutBlock(
            id: newId(), exercise: slug,
            sets: Self.draftSets(PlannedSets(sets: count), fact, quiet: quiet, newId: newId)
        )
        if hold?.block == block {
            hold = nil
        }
        if done.isEmpty {
            blocks[block] = fresh
        } else {
            blocks[block].sets = done
            blocks.insert(fresh, at: block + 1)
            if let running = hold, running.block > block {
                hold?.block += 1
            }
        }
        recomputeRecords(facts: facts)
    }

    /// Adds a move at the end, unless it is already in the session.
    public mutating func addMove(_ slug: String, sets: Int, facts: [String: MoveFacts], newId: () -> String) {
        guard let fact = facts[slug], !blocks.contains(where: { $0.exercise == slug }) else {
            return
        }
        let item = PlannedSets(sets: min(max(sets, 1), 20))
        blocks.append(WorkoutBlock(id: newId(), exercise: slug, sets: Self.draftSets(item, fact, quiet: quiet, newId: newId)))
    }

    /// Moves a block so that it ends up at index `to`.
    public mutating func moveBlock(from: Int, to: Int) {
        guard blocks.indices.contains(from), blocks.indices.contains(to), from != to else {
            return
        }
        let held = hold.flatMap { blocks.indices.contains($0.block) ? blocks[$0.block].id : nil }
        let block = blocks.remove(at: from)
        blocks.insert(block, at: to)
        if let held, let index = blocks.firstIndex(where: { $0.id == held }) {
            hold?.block = index
        }
    }
}
