import Foundation

extension OpenWorkout {
    /// Starts the countdown for an open set, aiming for its seconds. One runs at a time: a second start changes nothing.
    public mutating func startHold(_ at: SetPosition, now: Date) {
        guard hold == nil, exists(at), !blocks[at.block].sets[at.set].isDone else {
            return
        }
        hold = HoldTimer(block: at.block, set: at.set, targetSeconds: max(1, blocks[at.block].sets[at.set].reps), startedAt: now)
    }

    /// Ends the countdown early and logs the whole seconds held.
    @discardableResult
    public mutating func stopHold(facts: [String: MoveFacts], today: LocalDay, now: Date) -> TickResult {
        guard let running = hold else {
            return TickResult()
        }
        let elapsed = now.timeIntervalSince(running.startedAt).rounded(.down)
        let seconds = Int(min(max(elapsed, 1), Double(running.targetSeconds)))
        return logHold(running, seconds: seconds, facts: facts, today: today, at: now)
    }

    /// Drops the countdown without logging anything.
    public mutating func cancelHold() {
        hold = nil
    }

    /// Logs the target once the countdown has run out, stamped when it did. Nil while it is still running.
    public mutating func finishHoldIfDue(facts: [String: MoveFacts], today: LocalDay, now: Date) -> TickResult? {
        guard let running = hold else {
            return nil
        }
        let due = running.startedAt.addingTimeInterval(Double(running.targetSeconds))
        guard now >= due else {
            return nil
        }
        return logHold(running, seconds: running.targetSeconds, facts: facts, today: today, at: due)
    }

    /// Whole seconds left on the countdown, rounded up; nil when none is running.
    public func holdSecondsLeft(now: Date) -> Int? {
        hold.map { running in
            let left = Double(running.targetSeconds) - now.timeIntervalSince(running.startedAt)
            return Int(min(max(left.rounded(.up), 0), Double(running.targetSeconds)))
        }
    }

    private mutating func logHold(
        _ running: HoldTimer, seconds: Int, facts: [String: MoveFacts], today: LocalDay, at instant: Date
    ) -> TickResult {
        let position = SetPosition(block: running.block, set: running.set)
        hold = nil
        guard exists(position), !blocks[position.block].sets[position.set].isDone else {
            return TickResult()
        }
        let edited = blocks[position.block].sets[position.set].edited
        blocks[position.block].sets[position.set].reps = seconds
        // Stopping early says nothing about the sets still to come, so they keep their own target.
        blocks[position.block].sets[position.set].edited = edited && seconds == running.targetSeconds
        let result = tick(position, facts: facts, today: today, now: instant)
        blocks[position.block].sets[position.set].edited = edited
        return result
    }
}
