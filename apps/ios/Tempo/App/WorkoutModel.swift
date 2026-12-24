import Foundation
import Observation
import SwiftUI
import TempoCore

/// The live session on screen: the engine's value, the rest clock, and the saves that follow every tap.
@MainActor
@Observable
final class WorkoutModel {
    struct Rest: Equatable {
        var start: Date
        var end: Date

        var total: Double { end.timeIntervalSince(start) }
    }

    private(set) var open: OpenWorkout
    private(set) var facts: [String: MoveFacts]
    private(set) var rest: Rest?
    /// The set the "how hard was that" meter is open for.
    private(set) var ratingId: String?
    /// The set to bring into view, changed by ticks only.
    private(set) var focusId: String?
    private(set) var finishing = false

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var restTask: Task<Void, Never>?
    @ObservationIgnored private var holdTask: Task<Void, Never>?

    init(_ open: OpenWorkout, facts: [String: MoveFacts], app: AppModel, store: Store) {
        self.open = open
        self.facts = facts
        self.app = app
        self.store = store
        if open.hold != nil {
            watchHold()
        }
    }

    // MARK: Reading

    func set(_ at: SetPosition) -> DraftSet? {
        guard open.blocks.indices.contains(at.block), open.blocks[at.block].sets.indices.contains(at.set) else {
            return nil
        }
        return open.blocks[at.block].sets[at.set]
    }

    func position(of id: String) -> SetPosition? {
        for (block, item) in open.blocks.enumerated() {
            if let set = item.sets.firstIndex(where: { $0.id == id }) {
                return SetPosition(block: block, set: set)
            }
        }
        return nil
    }

    // MARK: Sets

    func tick(_ at: SetPosition) {
        guard let set = set(at) else {
            return
        }
        if set.isDone {
            Haptics.tick()
            open.untick(at, facts: facts)
            endRest()
            if ratingId == set.id {
                ratingId = nil
            }
            save()
            return
        }
        finished(open.tick(at, facts: facts, today: today, now: Date()), id: set.id)
    }

    /// What follows a logged set, however it was logged.
    private func finished(_ result: TickResult, id: String?, quiet: Bool = false) {
        if !quiet {
            result.records.isEmpty ? Haptics.done() : Haptics.success()
        }
        if let id, let at = position(of: id), let set = set(at), let move = facts[open.blocks[at.block].exercise]?.move {
            ratingId = app.person?.askRpe == true && !move.hold && set.rpe == nil ? id : nil
            if !result.records.isEmpty {
                UIAccessibility.post(notification: .announcement, argument: "New best")
            }
        }
        focusId = result.next.flatMap { self.set($0)?.id }
        if let seconds = result.restSeconds {
            startRest(seconds)
        } else {
            endRest()
        }
        save()
    }

    func stepWeight(_ at: SetPosition, by steps: Int) {
        edit { $0.adjustWeight(at, by: steps, unit: app.unit, facts: facts) }
    }

    func stepReps(_ at: SetPosition, by steps: Int) {
        edit { $0.adjustReps(at, by: steps, facts: facts) }
    }

    func setWeight(_ at: SetPosition, typed: Double) {
        edit { $0.setWeight(at, typed: typed, unit: app.unit) }
    }

    func setReps(_ at: SetPosition, _ reps: Int) {
        edit { $0.setReps(at, reps, facts: facts) }
    }

    func log(_ sets: [SetFact], block: Int) {
        let result = open.logShorthand(block: block, sets: sets, unit: app.unit, facts: facts, today: today, now: Date(), newId: newId)
        finished(result, id: nil)
    }

    // MARK: How hard it was

    func rate(_ id: String, _ rpe: Double?) {
        guard let at = position(of: id) else {
            return
        }
        edit { $0.setRpe(at, rpe) }
        ratingId = nil
    }

    func openRating(_ id: String) {
        ratingId = ratingId == id ? nil : id
    }

    func skipRating() {
        ratingId = nil
    }

    // MARK: Moves

    func addSet(block: Int) {
        edit { $0.addSet(block: block, newId: newId) }
    }

    func removeLastSet(block: Int) {
        guard open.blocks.indices.contains(block), let last = open.blocks[block].sets.lastIndex(where: { !$0.isDone }) else {
            return
        }
        edit { $0.removeSet(SetPosition(block: block, set: last), facts: facts) }
    }

    func removeMove(block: Int) {
        edit { $0.removeMove(block: block, facts: facts) }
        endRest()
    }

    func moveBlock(from: Int, to: Int) {
        edit { $0.moveBlock(from: from, to: to) }
    }

    func swap(block: Int, to slug: String) async -> Bool {
        guard await learn(slug) else {
            return false
        }
        edit { $0.swap(block: block, to: slug, facts: facts, newId: newId) }
        return true
    }

    func add(_ slug: String) async -> Bool {
        guard await learn(slug) else {
            return false
        }
        edit { $0.addMove(slug, sets: 3, facts: facts, newId: newId) }
        focusId = open.blocks.last?.sets.first?.id
        return true
    }

    /// Reads a move's history before it joins the session.
    private func learn(_ slug: String) async -> Bool {
        if facts[slug] != nil {
            return true
        }
        guard let fact = try? await store.facts(for: [slug], day: today)[slug] else {
            return false
        }
        facts[slug] = fact
        return true
    }

    /// A person's own weight step or rest time counts from the next tap.
    func use(_ pref: MovePref, for slug: String) {
        facts[slug]?.weightStepKg = pref.weightStepKg
        facts[slug]?.restSeconds = pref.restSeconds
    }

    // MARK: Holds

    func startHold(_ at: SetPosition) {
        Haptics.done()
        endRest()
        edit { $0.startHold(at, now: Date()) }
        watchHold()
        if let hold = open.hold {
            let name = app.catalogue[open.blocks[hold.block].exercise]?.name ?? "Hold"
            RestNotice.schedule(at: hold.startedAt.addingTimeInterval(Double(hold.targetSeconds)), title: "\(name) done", on: app.comfort)
        }
    }

    func stopHold() {
        let id = open.hold.flatMap { set(SetPosition(block: $0.block, set: $0.set))?.id }
        closeHold()
        finished(open.stopHold(facts: facts, today: today, now: Date()), id: id)
    }

    func cancelHold() {
        closeHold()
        edit { $0.cancelHold() }
    }

    private func watchHold() {
        guard let hold = open.hold else {
            return
        }
        holdTask?.cancel()
        UIApplication.shared.isIdleTimerDisabled = true
        let due = hold.startedAt.addingTimeInterval(Double(hold.targetSeconds))
        holdTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, due.timeIntervalSinceNow)))
            if !Task.isCancelled {
                self?.holdDue(at: due)
            }
        }
    }

    private func holdDue(at due: Date) {
        let id = open.hold.flatMap { set(SetPosition(block: $0.block, set: $0.set))?.id }
        guard let result = open.finishHoldIfDue(facts: facts, today: today, now: Date()) else {
            return
        }
        closeHold()
        let late = Date().timeIntervalSince(due) > 1.5
        if !late {
            Haptics.success()
            RestNotice.chime(on: app.comfort)
        }
        finished(result, id: id, quiet: true)
    }

    private func closeHold() {
        holdTask?.cancel()
        holdTask = nil
        RestNotice.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: Rest

    private func startRest(_ seconds: Int) {
        let now = Date()
        rest = Rest(start: now, end: now.addingTimeInterval(Double(seconds)))
        watchRest(announce: true)
    }

    func addRest(_ seconds: Int = 15) {
        guard var rest else {
            return
        }
        Haptics.tick()
        rest.end = rest.end.addingTimeInterval(Double(seconds))
        self.rest = rest
        watchRest(announce: false)
    }

    func endRest() {
        restTask?.cancel()
        restTask = nil
        if rest != nil {
            rest = nil
            RestNotice.cancel()
        }
    }

    private func watchRest(announce: Bool) {
        guard let end = rest?.end else {
            return
        }
        restTask?.cancel()
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            if !Task.isCancelled {
                self?.restDue(at: end)
            }
        }
        RestNotice.schedule(at: end, title: "Rest done", body: nextLine.map { "Next: \($0)" }, on: app.comfort)
    }

    private func restDue(at end: Date) {
        rest = nil
        RestNotice.cancel()
        // Coming back to the app long after the rest ended is not news.
        guard Date().timeIntervalSince(end) < 1.5 else {
            return
        }
        Haptics.success()
        RestNotice.chime(on: app.comfort)
        app.show(Toast(icon: "clock", title: "Rest done", note: nextLine.map { "Next: \($0)" }))
    }

    /// "Bench press, 82.5 x 5"
    var nextLine: String? {
        guard let at = open.nextSet, let set = set(at) else {
            return nil
        }
        let move = app.catalogue[open.blocks[at.block].exercise]
        return "\(move?.name ?? "Next move"), \(SetWords(move: move, unit: app.unit).one(set.fact))"
    }

    /// "82.5 x 5" alone, for the rest pill.
    var nextShort: String? {
        open.nextSet.flatMap { at in
            set(at).map { SetWords(move: app.catalogue[open.blocks[at.block].exercise], unit: app.unit).one($0.fact) }
        }
    }

    func sceneChanged(active: Bool) {
        if active, let rest, rest.end <= Date() {
            endRest()
        }
        if active, let hold = open.hold {
            let due = hold.startedAt.addingTimeInterval(Double(hold.targetSeconds))
            if due <= Date() {
                holdDue(at: due)
            }
        }
        if !active {
            save()
        }
    }

    // MARK: Saving and ending

    private var today: LocalDay { LocalDay(Date(), in: .current) }

    private func newId() -> String {
        store.newId(now: Date())
    }

    private func edit(_ change: (inout OpenWorkout) -> Void) {
        var next = open
        change(&next)
        guard next != open else {
            return
        }
        open = next
        save()
    }

    /// Saves the newest state. Taps made during a save are caught by the next round, so nothing queues up.
    func save() {
        dirty = true
        guard saving == nil else {
            return
        }
        saving = Task {
            while dirty {
                dirty = false
                do {
                    try await store.saveOpen(open, now: Date())
                } catch {
                    LaunchClock.log.error("session save failed: \(error.localizedDescription, privacy: .public)")
                    app.show(Toast(icon: "x", title: "That set did not save", note: "It is still here. The next tap tries again."))
                    break
                }
            }
            saving = nil
        }
    }

    private func flush() async {
        while dirty || saving != nil {
            if saving == nil {
                save()
            }
            await saving?.value
            if dirty {
                // The last save failed; finishing will report it.
                break
            }
        }
    }

    func finish() async {
        guard !finishing else {
            return
        }
        finishing = true
        defer { finishing = false }
        closeHold()
        endRest()
        open.cancelHold()
        let ended = Date()
        let earlier = app.app.sessions
        let had = Set(app.app.milestones.keys)
        await flush()
        do {
            try await store.finishOpen(open, at: ended)
            let summary = SessionSummary.make(open, facts: facts, earlier: earlier, endedAt: ended)
            try await app.reload()
            let earned = Milestone.allCases.filter { app.app.milestones[$0] != nil && !had.contains($0) }
            app.endWorkout(SummaryModel(summary, open: open, facts: facts, earned: earned, before: earlier.last?.localDay, app: app))
            Haptics.success()
        } catch {
            LaunchClock.log.error("finish failed: \(error.localizedDescription, privacy: .public)")
            app.show(Toast(icon: "x", title: "The session did not save", note: "Your sets are still here. Try again."))
        }
    }

    /// Drops the session and everything ticked in it.
    func leave() async {
        closeHold()
        endRest()
        await saving?.value
        dirty = false
        do {
            try await store.leaveOpen(id: open.id, now: Date())
            app.endWorkout(nil)
            try await app.reload()
        } catch {
            app.show(Toast(icon: "x", title: "That did not work", note: "Try again."))
        }
    }
}
