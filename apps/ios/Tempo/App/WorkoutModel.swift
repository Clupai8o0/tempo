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
    /// The open set whose numbers are on the dials.
    private(set) var dialId: String?
    private(set) var finishing = false
    /// Something was typed, swapped or logged, so closing asks before it throws the session away.
    private(set) var touched: Bool
    /// The session is over or thrown away; nothing may write it again.
    @ObservationIgnored private var ended = false

    /// While the session is being closed, a tap would change what is on screen but not what is saved.
    private var locked: Bool { finishing || ended }

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var restTask: Task<Void, Never>?
    @ObservationIgnored private var holdTask: Task<Void, Never>?

    init(_ open: OpenWorkout, facts: [String: MoveFacts], app: AppModel, store: Store, touched: Bool = false) {
        self.open = open
        self.touched = touched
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
        guard !locked, let set = set(at) else {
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

    /// What follows a logged set, however it was logged. Its rest counts from `start`.
    private func finished(_ result: TickResult, id: String?, quiet: Bool = false, restFrom start: Date = Date()) {
        settleHold()
        if !quiet {
            result.records.isEmpty ? Haptics.done() : Haptics.success()
        }
        if let id, let at = position(of: id), let set = set(at), let move = facts[open.blocks[at.block].exercise]?.move {
            ratingId = app.person?.askRpe == true && !move.hold && set.rpe == nil ? id : nil
        }
        let logged = quiet ? nil : id.flatMap(position).map { "Set \($0.set + 1) logged" }
        let news = [logged, result.records.isEmpty ? nil : "New best"].compactMap(\.self)
        if !news.isEmpty {
            UIAccessibility.post(notification: .announcement, argument: news.joined(separator: ". "))
        }
        focusId = result.next.flatMap { self.set($0)?.id }
        // A countdown can end while another set is on the dials: those stay.
        if dialAt == nil {
            dialId = nil
        }
        // A countdown that is still running is not rest, and it needs the notice for itself.
        if let seconds = result.restSeconds, open.hold == nil {
            startRest(seconds, from: start)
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

    // MARK: Dials

    /// The set on the dials, for as long as it is there and still open.
    var dialAt: SetPosition? {
        guard let dialId, let at = position(of: dialId), set(at)?.isDone == false else {
            return nil
        }
        return at
    }

    /// Puts a set on the dials, or takes it off when it is there already.
    func toggleDial(_ id: String) {
        guard !locked else {
            return
        }
        Haptics.tap()
        dialId = dialId == id ? nil : id
    }

    func closeDial() {
        dialId = nil
    }

    /// A ruler can still be coasting after its pad closed, so a dial only changes the set that is on it.
    func dialWeight(_ id: String, to value: Double) {
        guard dialId == id, let at = dialAt else {
            return
        }
        edit { $0.dialWeight(at, to: value, unit: app.unit, facts: facts) }
    }

    func dialReps(_ id: String, to value: Double) {
        guard dialId == id, let at = dialAt else {
            return
        }
        setReps(at, Int(value))
    }

    func weightStep(_ at: SetPosition) -> Double {
        open.weightStep(at, unit: app.unit, facts: facts) ?? 2.5
    }

    func machine(_ at: SetPosition) -> Machine? {
        open.blocks[safe: at.block].flatMap { facts[$0.exercise]?.machine }
    }

    /// Gives an open set the numbers of an earlier one.
    func copy(_ fact: SetFact, to at: SetPosition) {
        edit { $0.copy(fact, to: at) }
    }

    func log(_ sets: [SetFact], block: Int) {
        guard !locked, !sets.isEmpty else {
            return
        }
        touched = true
        ratingId = nil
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
        // The list can change while the history is read, so the block is found again by its id.
        guard let id = open.blocks[safe: block]?.id, await learn(slug), let block = open.blocks.firstIndex(where: { $0.id == id }) else {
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

    /// A person's own weight step, rest time or machine counts from the next tap.
    func use(_ slug: String, _ change: (inout MovePref) -> Void) {
        guard let old = facts[slug] else {
            return
        }
        var pref = MovePref(weightStepKg: old.weightStepKg, restSeconds: old.restSeconds, machine: old.machine)
        change(&pref)
        facts[slug]?.weightStepKg = pref.weightStepKg
        facts[slug]?.restSeconds = pref.restSeconds
        guard old.machine != pref.machine else {
            return
        }
        facts[slug]?.machine = pref.machine
        // The sets still to do start on weights this machine has.
        edit { $0.fit(slug, facts: facts) }
    }

    // MARK: Holds

    func startHold(_ at: SetPosition) {
        guard !locked else {
            return
        }
        guard open.hold == nil else {
            app.show(Toast(icon: "x", title: "A hold is still running", note: "Stop it first."))
            return
        }
        Haptics.done()
        endRest()
        dialId = nil
        edit { $0.startHold(at, now: Date()) }
        watchHold()
        noticeHold()
    }

    /// Tells a locked phone when the hold is over.
    private func noticeHold() {
        if let hold = open.hold {
            let name = app.catalogue[open.blocks[hold.block].exercise]?.name ?? "Hold"
            RestNotice.schedule(at: hold.startedAt.addingTimeInterval(Double(hold.targetSeconds)), title: "\(name) done", on: app.comfort)
        }
    }

    func stopHold() {
        guard !locked, open.hold != nil else {
            return
        }
        let id = open.hold.flatMap { set(SetPosition(block: $0.block, set: $0.set))?.id }
        closeHold()
        finished(open.stopHold(facts: facts, today: today, now: Date()), id: id)
    }

    func cancelHold() {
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
        guard !locked else {
            return
        }
        let id = open.hold.flatMap { set(SetPosition(block: $0.block, set: $0.set))?.id }
        // The set belongs to the day the countdown ended, not the day the app was opened again.
        let day = LocalDay(due, in: .current)
        let now = Date()
        guard let result = open.finishHoldIfDue(facts: facts, today: day, now: now) else {
            // The clock was set back while it ran, so there is more of it to wait for.
            if due > now {
                watchHold()
                noticeHold()
            }
            return
        }
        closeHold()
        let late = Date().timeIntervalSince(due) > 1.5
        if !late {
            Haptics.success()
            RestNotice.chime(on: app.comfort)
        }
        finished(result, id: id, quiet: true, restFrom: due)
    }

    /// An edit can take the held set away; the countdown, its notice and the lit screen go with it.
    private func settleHold() {
        if holdTask != nil, open.hold == nil {
            closeHold()
        }
    }

    private func closeHold() {
        holdTask?.cancel()
        holdTask = nil
        RestNotice.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: Rest

    private func startRest(_ seconds: Int, from start: Date) {
        let end = start.addingTimeInterval(Double(seconds))
        // A hold that ended while the app was away can have its whole rest behind it.
        guard end > Date() else {
            endRest()
            return
        }
        rest = Rest(start: start, end: end)
        watchRest()
    }

    func addRest(_ seconds: Int = 15) {
        guard !locked, var rest, seconds != 0 else {
            return
        }
        Haptics.tick()
        rest.end = rest.end.addingTimeInterval(Double(seconds))
        // Slid back past now: that is a skip.
        guard rest.end > Date() else {
            endRest()
            return
        }
        self.rest = rest
        watchRest()
    }

    func endRest() {
        restTask?.cancel()
        restTask = nil
        if rest != nil {
            rest = nil
        }
        // Even with no rest here, one from before the app was closed can still have a notice waiting.
        if open.hold == nil {
            RestNotice.cancel()
        }
    }

    private func watchRest() {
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
        restTask?.cancel()
        restTask = nil
        rest = nil
        RestNotice.cancel()
        // Coming back to the app long after the rest ended is not news, and neither is a rest in a closed session.
        guard !locked, Date().timeIntervalSince(end) < 1.5 else {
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
        guard !locked else {
            return
        }
        if active, let rest, rest.end <= Date() {
            restDue(at: rest.end)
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
        guard !locked else {
            return
        }
        var next = open
        change(&next)
        guard next != open else {
            return
        }
        open = next
        touched = true
        settleHold()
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
                    // Still owed: finishing and leaving try once more, and nobody else gets the phone before it is saved.
                    dirty = true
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
        guard !locked else {
            return
        }
        finishing = true
        defer { finishing = false }
        let end = Date()
        let earlier = app.app.sessions
        let had = Set(app.app.milestones.keys)
        let hadMedals = app.app.medals
        await flush()
        // One copy for the store and the summary, so they can never disagree.
        var final = open
        final.cancelHold()
        do {
            try await store.finishOpen(final, at: end)
        } catch {
            LaunchClock.log.error("finish failed: \(error.localizedDescription, privacy: .public)")
            app.show(Toast(icon: "x", title: "The session did not save", note: "Your sets are still here. Try again."))
            finishing = false
            watchHold()
            return
        }
        ended = true
        silence()
        let summary = SessionSummary.make(final, facts: facts, earlier: earlier, endedAt: end)
        await refresh()
        let earned = Milestone.allCases.filter { app.app.milestones[$0] != nil && !had.contains($0) }
        app.endWorkout(SummaryModel(summary, open: final, facts: facts, earned: earned, medals: MedalGain.between(hadMedals, app.app.medals), before: earlier.last?.localDay, app: app))
        Haptics.success()
    }

    /// Drops the session and everything ticked in it.
    func leave() async {
        guard !locked else {
            return
        }
        await standDown()
        do {
            try await store.leaveOpen(id: open.id, now: Date())
        } catch {
            LaunchClock.log.error("leave failed: \(error.localizedDescription, privacy: .public)")
            carryOn()
            app.show(Toast(icon: "x", title: "That did not work", note: "Try again."))
            return
        }
        silence()
        app.endWorkout(nil)
        await refresh()
    }

    /// Stops all writing, and waits for the save that is under way. Called before the session is deleted:
    /// a tap or a locked phone in between would write it back.
    func standDown() async {
        ended = true
        dirty = false
        await saving?.value
    }

    /// Steps aside for someone else on this phone. The session stays open in the log, to go on with later,
    /// but nothing here runs or writes any more. False when a set could not be saved.
    func park() async -> Bool {
        guard !locked else {
            return false
        }
        finishing = true
        defer { finishing = false }
        await flush()
        guard !dirty else {
            return false
        }
        ended = true
        silence()
        return true
    }

    /// The delete did not go through, so the session goes on.
    func carryOn() {
        ended = false
        watchHold()
    }

    /// No countdown, notice or lit screen may outlive the session.
    func silence() {
        closeHold()
        endRest()
    }

    /// The session itself is safe by now, so a failed read only leaves the other screens behind until the next one.
    private func refresh() async {
        do {
            try await app.reload()
        } catch {
            LaunchClock.log.error("reload failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
