import Foundation
import Observation
import SwiftUI
import TempoCore
import UIKit

/// The whole app's state: one snapshot of the database, what is worked out from it, and where the person is.
/// Screens read this and call `change` to write; every write is followed by a fresh snapshot.
@MainActor
@Observable
final class AppModel {
    enum Phase {
        case loading, firstRun, ready, broken
    }

    private(set) var phase = Phase.loading
    private(set) var app = Snapshot(food: FoodSnapshot(day: LocalDay(number: 0)))
    private(set) var catalogue = Catalogue(moves: [])
    private(set) var day = DayModel.empty
    private(set) var today = LocalDay(Date(), in: .current)
    /// Goes up with every fresh snapshot, for screens that read more than the snapshot holds.
    private(set) var version = 0

    var tab = Tab.home {
        didSet { visited.insert(tab) }
    }
    /// Tabs that were opened at least once; only those are built.
    private(set) var visited: Set<Tab> = [.home]
    /// Pushed screens, one stack per tab.
    var paths: [Tab: [Route]] = [:]
    var sheet: Sheet? {
        didSet { sheetTurn += 1 }
    }
    /// Changes whenever a sheet opens or closes, so work that ends late can tell whether its own is still up.
    @ObservationIgnored private(set) var sheetTurn = 0
    /// Preview, live workout and summary, over everything else.
    var train: TrainStage?
    private(set) var workout: WorkoutModel?
    /// The plan open on the plan page.
    var draft: PlanDraft?
    /// Shown by the launch read-out: proof that the database really opened.
    private(set) var databaseStatus = "not opened"
    private(set) var toast: Toast?
    var comfort = Comfort.load() {
        didSet { comfort.save() }
    }

    let pictures = PictureBook()
    #if FOOD_AI
    let machines = MachineDesk()
    #endif

    @ObservationIgnored private(set) var store: Store?
    @ObservationIgnored private var bundled = Catalogue(moves: [])
    @ObservationIgnored private var writes: Task<Bool, Never>?
    /// Reloads are numbered as they start, so a slow one never puts old data back over a newer one's.
    @ObservationIgnored private var reloads = (started: 0, applied: 0)
    /// Edits to the person that are on screen but not saved yet.
    @ObservationIgnored private var personEdits = 0
    @ObservationIgnored private var toastAction: (() -> Void)?
    @ObservationIgnored private var toastTimer: Task<Void, Never>?

    /// The palette of the last run, so the first frame already has the right colours.
    private(set) var palette = Palette.named(UserDefaults.standard.string(forKey: "theme"))

    var person: Person? { app.person }
    var unit: WeightUnit { app.person?.unit ?? .kg }
    var firstName: String { app.person?.displayName.split(separator: " ").first.map(String.init) ?? "" }

    // MARK: Start and refresh

    /// Opens the database and the catalogue off the main thread, then shows the app.
    func start() async {
        guard store == nil else {
            return
        }
        phase = .loading
        do {
            let opened = try await Task.detached(priority: .userInitiated) {
                async let catalogue = Catalogue.bundled()
                #if DEBUG
                if let demo = Demo.name {
                    return try await Demo.open(demo, catalogue: try await catalogue)
                }
                #endif
                let database = try AppDatabase.openOnDisk()
                return Store(database: database, catalogue: try await catalogue)
            }.value
            store = opened
            bundled = opened.catalogue
            try await reload()
            databaseStatus = "SQLite open, \(app.sessions.count) sessions"
            // Before anything can be tapped: starting a new session would close the unfinished one.
            if let open = app.open {
                try await resume(open)
            }
            phase = app.person == nil ? .firstRun : .ready
            #if DEBUG
            if Demo.name != nil {
                await Demo.pictures(pictures, today: today)
                RestNotice.enabled = false
                openDemoPlace()
            }
            #endif
            Task {
                await pictures.load()
            }
            Task.detached(priority: .background) {
                ExportFile.clean()
                #if FOOD_AI
                await MealPhotos.tidy(opened)
                #endif
            }
        } catch {
            LaunchClock.log.error("start failed: \(error.localizedDescription, privacy: .public)")
            store = nil
            phase = .broken
        }
    }

    /// Reads everything again. A new day, a write and a return to the app all come through here.
    func reload() async throws {
        guard let store else {
            return
        }
        reloads.started += 1
        let mine = reloads.started
        let now = Date()
        let zone = TimeZone.current
        let bundled = bundled
        let moves = catalogue.moves.count
        let custom = [app.customMoves, app.retiredMoves]
        let current = catalogue
        var fresh = try await store.snapshot(now: now, zone: zone)
        if personEdits > 0, let shown = app.person {
            fresh.person = shown
        }
        let snapshot = fresh
        let today = LocalDay(now, in: zone)
        let (merged, day) = await Task.detached(priority: .userInitiated) {
            // The merged catalogue only changes with the person's own moves.
            let merged = moves > 0 && custom == [snapshot.customMoves, snapshot.retiredMoves]
                ? current : bundled.adding(custom: snapshot.customMoves, retired: snapshot.retiredMoves)
            return (merged, DayModel(snapshot, catalogue: merged, today: today))
        }.value
        guard mine > reloads.applied else {
            return
        }
        reloads.applied = mine
        // An edit made while this was reading is newer than what it read.
        if personEdits > 0, let shown = app.person {
            fresh.person = shown
        }
        catalogue = merged
        self.today = today
        app = fresh
        self.day = day
        version += 1
        apply(theme: fresh.person?.theme)
    }

    /// The day may have changed while the app was away, and a rest that is still running needs a notice.
    func sceneChanged(active: Bool) {
        workout?.sceneChanged(active: active)
        #if FOOD_AI
        if active {
            sendMachinePhotos()
        }
        #endif
        guard active, phase == .ready else {
            return
        }
        Task {
            try? await reload()
        }
    }

    /// Reads everything again when the day turns over with the app still open: at midnight for training, at 4 for food.
    func watchDays() async {
        while !Task.isCancelled {
            let now = Date()
            let turns = [0, 4].compactMap {
                Calendar.current.nextDate(after: now, matching: DateComponents(hour: $0, minute: 0, second: 0), matchingPolicy: .nextTime)
            }
            guard let turn = turns.min() else {
                return
            }
            // A little late, so the clock has surely passed it.
            try? await Task.sleep(for: .seconds(turn.timeIntervalSince(now) + 0.5), clock: .continuous)
            if !Task.isCancelled && phase == .ready {
                try? await reload()
            }
        }
    }

    func apply(theme: String?) {
        guard let theme, theme != palette.id else {
            return
        }
        palette = Palette.named(theme)
        UserDefaults.standard.set(theme, forKey: "theme")
    }

    // MARK: Writes

    /// One write at a time, in the order they were asked for, each followed by a fresh snapshot.
    /// The task's value says whether it was saved.
    @discardableResult
    func change(_ work: @escaping @Sendable (Store) async throws -> Void) -> Task<Bool, Never> {
        let before = writes
        let task = Task { [weak self] in
            _ = await before?.value
            guard let self, let store = self.store else {
                return false
            }
            do {
                try await work(store)
                // Whatever is still being read may be from before this write, so it is not shown.
                self.reloads.applied = self.reloads.started
                try await self.reload()
                return true
            } catch {
                LaunchClock.log.error("write failed: \(error.localizedDescription, privacy: .public)")
                self.show(Toast(icon: "x", title: "That did not save", note: "Your other data is safe. Try again."))
                // Back to what is stored, so nothing on screen claims to be saved.
                try? await self.reload()
                return false
            }
        }
        writes = task
        return task
    }

    func updatePerson(_ edit: (inout Person) -> Void) {
        guard var person = app.person else {
            return
        }
        edit(&person)
        let saved = person
        // Shown at once; the write follows.
        app.person = saved
        apply(theme: saved.theme)
        personEdits += 1
        change { [weak self] store in
            do {
                try await store.updatePerson(saved, now: Date())
            } catch {
                await self?.personSaved()
                throw error
            }
            await self?.personSaved()
        }
    }

    /// Changes part of what an exercise remembers. Shown at once; the write follows and touches that part only.
    func updatePref(_ slug: String, _ edit: @escaping @Sendable (inout MovePref) -> Void) {
        var pref = app.prefs[slug] ?? MovePref()
        edit(&pref)
        app.prefs[slug] = pref
        workout?.use(slug, edit)
        change { try await $0.updateMovePref(exercise: slug, now: Date(), edit) }
    }

    private func personSaved() {
        personEdits -= 1
    }

    func finishFirstRun(_ person: Person, weekGoal: Int) async {
        _ = await change { store in
            let now = Date()
            try await store.createPerson(person, now: now)
            try await store.setWeekGoal(weekGoal, now: now, zone: .current)
        }.value
        if app.person != nil {
            phase = .ready
        }
    }

    /// Back to a phone that has never seen Tempo.
    func deleteEverything() async {
        // An Undo still on screen would bring back something that was just asked to be gone.
        hideToast()
        // Pictures first: once the profile is gone, nothing would lead back to a picture left behind.
        do {
            try await pictures.deleteAll()
        } catch {
            LaunchClock.log.error("pictures not deleted: \(PictureWords.fault(error), privacy: .public)")
            show(Toast(icon: "x", title: "Some pictures are still here", note: "Nothing else was deleted. Try again."))
            return
        }
        await workout?.standDown()
        _ = await change { try await $0.deleteEverything() }.value
        if app.person == nil {
            // Once more, for anything that was saved or said while the rest was being deleted.
            try? await pictures.deleteAll()
            hideToast()
            sheet = nil
            workout?.silence()
            ExportFile.clean()
            #if FOOD_AI
            MealPhotos.deleteAll()
            UserDefaults.standard.removeObject(forKey: ReadConsent.key)
            machines.putAllAway()
            UserDefaults.standard.removeObject(forKey: MachineConsent.key)
            #endif
            workout = nil
            train = nil
            paths = [:]
            tab = .home
            phase = .firstRun
        } else {
            workout?.carryOn()
        }
    }

    // MARK: Messages

    func show(_ toast: Toast, action: (() -> Void)? = nil) {
        toastTimer?.cancel()
        toastAction = action
        withAnimation(Motion.pick(Motion.slow, calm: comfort.calm)) {
            self.toast = toast
        }
        UIAccessibility.post(notification: .announcement, argument: [toast.title, toast.note].compactMap(\.self).joined(separator: ". "))
        toastTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(action == nil ? 2.8 : 5))
            if !Task.isCancelled {
                self?.hideToast()
            }
        }
    }

    func hideToast() {
        toastTimer?.cancel()
        withAnimation(Motion.pick(Motion.base, calm: comfort.calm)) {
            toast = nil
        }
        toastAction = nil
    }

    func tapToast() {
        let action = toastAction
        hideToast()
        action?()
    }

    // MARK: Going places

    /// Closes a sheet once its work is done, unless the person has moved on to another one.
    func closeSheet(ifStill turn: Int) {
        if sheetTurn == turn {
            sheet = nil
        }
    }

    func open(_ route: Route) {
        paths[tab, default: []].append(route)
    }

    func back() {
        if paths[tab]?.isEmpty == false {
            paths[tab]?.removeLast()
        }
    }

    /// The dock: a second tap on the current place goes back to its top.
    func pick(_ tab: Tab) {
        if tab == .train {
            openTraining()
        } else if tab == self.tab {
            paths[tab] = []
        } else {
            self.tab = tab
        }
    }

    // MARK: Training

    /// Back into the live workout, or on to today's session.
    func openTraining() {
        train = workout == nil ? .preview : .workout
    }

    /// Starts today's lines as they were trimmed on the preview.
    func startWorkout(_ lines: [FitLine]) async {
        guard let store, workout == nil else {
            return
        }
        let now = Date()
        let session = day.session
        let slugs = lines.filter(\.kept).map(\.line.exercise)
        guard let facts = try? await store.facts(for: slugs, day: today) else {
            show(Toast(icon: "x", title: "The session did not open", note: "Try again."))
            return
        }
        // A second tap on Start can get here while the first is still reading, and so can Close.
        guard workout == nil, train == .preview else {
            return
        }
        let open = OpenWorkout.start(
            id: store.newId(now: now), lines: lines, planId: session.planId, planName: session.name,
            quiet: app.isQuiet(on: today), facts: facts, unit: unit, now: now, zone: .current
        ) {
            store.newId(now: now)
        }
        workout = WorkoutModel(open, facts: facts, app: self, store: store)
        workout?.save()
        train = .workout
    }

    /// Throws when it cannot be read back: the app must not open without it, or the next start would close it.
    private func resume(_ open: OpenWorkout) async throws {
        guard let store, workout == nil else {
            return
        }
        let facts = try await store.facts(for: open.slugs, day: today)
        workout = WorkoutModel(open, facts: facts, app: self, store: store, touched: true)
    }

    /// The live session is over: `summary` when it was finished, nil when it was left.
    func endWorkout(_ summary: SummaryModel?) {
        workout = nil
        if let summary {
            train = .summary(summary)
        } else {
            train = nil
        }
    }
}

/// What the training cover shows.
enum TrainStage: Equatable {
    case preview
    case workout
    case summary(SummaryModel)

    static func == (a: TrainStage, b: TrainStage) -> Bool {
        switch (a, b) {
        case (.preview, .preview), (.workout, .workout):
            return true
        case (.summary(let x), .summary(let y)):
            return x === y
        default:
            return false
        }
    }
}

/// Screens opened from a tab.
enum Route: Hashable {
    case lift(String)
    case week
    case plan(String)
    case newPlan(weekday: Int?)
    case receipts
    case medals
    case settings
    case profile
    case data
    case foodDay
    case foodTarget
    case weights
    case pictures
}

/// Settings that belong to this phone, not to the training log.
struct Comfort: Codable, Equatable {
    var calm = false
    var largeText = false
    var restSound = true
    var restNotice = true

    static func load() -> Comfort {
        guard let data = UserDefaults.standard.data(forKey: "comfort"), let saved = try? JSONDecoder().decode(Comfort.self, from: data) else {
            return Comfort()
        }
        return saved
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "comfort")
    }
}
