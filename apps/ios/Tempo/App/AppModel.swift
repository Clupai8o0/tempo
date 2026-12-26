import Foundation
import Observation
import SwiftUI
import TempoCore
import UIKit

/// One person's whole app: a snapshot of their database, what is worked out from it, and where they are.
/// Screens read this and call `change` to write; every write is followed by a fresh snapshot.
@MainActor
@Observable
final class AppModel {
    enum Phase {
        case loading, firstRun, ready, broken
    }

    private(set) var phase = Phase.loading {
        didSet {
            if phase == .ready {
                startSync()
            }
        }
    }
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
    var comfort: Comfort {
        didSet { comfort.save(in: settings) }
    }

    let pictures: PictureBook
    let sync = SyncModel()
    #if FOOD_AI
    let machines = MachineDesk()
    let mealPhotos: MealPhotos
    #endif
    /// This person's own switches, next to their database.
    @ObservationIgnored let settings: UserDefaults
    @ObservationIgnored let session: AccountSession

    /// Called when the name, picture or theme may have changed, for the list of people.
    @ObservationIgnored var personChanged: ((Person) -> Void)?
    /// The server no longer accepts this person's sign-in.
    @ObservationIgnored var signedOut: (() -> Void)?
    /// Called when everything here was deleted.
    @ObservationIgnored var emptied: (() async -> Void)?
    /// Just before the database is emptied.
    @ObservationIgnored var emptying: (() async -> Void)?

    @ObservationIgnored private let profile: DeviceProfile
    @ObservationIgnored private let place: ProfilePlace
    /// Whose account the workouts go to; nil when there is no sign-in.
    @ObservationIgnored private var account: Account?
    /// Someone else has the phone now. Nothing here may write any more.
    @ObservationIgnored private var closed = false
    /// Signed out, being put away or being emptied: sync stays off.
    @ObservationIgnored private var syncHeld = false
    @ObservationIgnored private var syncStart: Task<Void, Never>?

    @ObservationIgnored private(set) var store: Store?
    @ObservationIgnored private var bundled = Catalogue(moves: [])
    @ObservationIgnored private var writes: Task<Bool, Never>?
    /// Reloads are numbered as they start, so a slow one never puts old data back over a newer one's.
    @ObservationIgnored private var reloads = (started: 0, applied: 0)
    /// Edits to the person that are on screen but not saved yet.
    @ObservationIgnored private var personEdits = 0
    @ObservationIgnored private var toastAction: (() -> Void)?
    @ObservationIgnored private var toastTimer: Task<Void, Never>?

    private(set) var palette: Palette

    var person: Person? { app.person }
    var unit: WeightUnit { app.person?.unit ?? .kg }
    var firstName: String { app.person?.displayName.split(separator: " ").first.map(String.init) ?? "" }

    init(_ profile: DeviceProfile, support: URL, session: AccountSession) {
        let place = ProfilePlace(id: profile.id, in: support)
        let settings = ProfileSettings.of(profile.id)
        self.profile = profile
        self.place = place
        self.settings = settings
        self.session = session
        account = profile.needsSignIn ? nil : profile.account
        comfort = Comfort.load(from: settings)
        // From the list, so the first frame already has the right colours.
        palette = Palette.named(profile.theme)
        pictures = PictureBook(place.pictures)
        #if FOOD_AI
        mealPhotos = MealPhotos(folder: place.mealPhotos)
        #endif
        sync.signedOut = { [weak self] in
            self?.account = nil
            self?.signedOut?()
        }
        sync.arrived = { [weak self] report in
            await self?.synced(report)
        }
    }

    // MARK: Start and refresh

    /// Opens the database and the catalogue off the main thread, then shows the app.
    func start() async {
        guard store == nil, !closed else {
            return
        }
        phase = .loading
        let (place, profile) = (place, profile)
        do {
            let opened = try await Task.detached(priority: .userInitiated) {
                async let catalogue = Catalogue.bundled()
                #if DEBUG
                if let demo = Demo.name {
                    return try await Demo.open(demo, for: profile, catalogue: try await catalogue)
                }
                #endif
                let database = try AppDatabase.openOnDisk(in: place.database)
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
            #if FOOD_AI
            let mealPhotos = mealPhotos
            #endif
            Task.detached(priority: .background) {
                ExportFile.clean()
                #if FOOD_AI
                await mealPhotos.tidy(opened)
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
        if let person = fresh.person {
            personChanged?(person)
        }
    }

    /// The day may have changed while the app was away, and a rest that is still running needs a notice.
    func sceneChanged(active: Bool) {
        workout?.sceneChanged(active: active)
        #if FOOD_AI
        if active {
            sendMachinePhotos()
        }
        #endif
        sync.sceneChanged(active: active)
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
    }

    // MARK: Writes

    /// One write at a time, in the order they were asked for, each followed by a fresh snapshot.
    /// The task's value says whether it was saved.
    @discardableResult
    func change(_ work: @escaping @Sendable (Store) async throws -> Void) -> Task<Bool, Never> {
        let before = writes
        let task = Task { [weak self] in
            _ = await before?.value
            guard let self, let store = self.store, !self.closed else {
                return false
            }
            do {
                try await work(store)
                self.sync.soon()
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
        personChanged?(saved)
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

    /// The welcome is over.
    func firstRunDone() {
        phase = .ready
    }

    /// Back to a phone that has never seen this person. Their account, if they have one, keeps its workouts.
    func deleteEverything() async {
        // An Undo still on screen would bring back something that was just asked to be gone.
        hideToast()
        // First, so nothing that is deleted here is on its way back at the same time.
        await stopSync()
        // Pictures first: once the profile is gone, nothing would lead back to a picture left behind.
        do {
            try await pictures.deleteAll()
        } catch {
            LaunchClock.log.error("pictures not deleted: \(PictureWords.fault(error), privacy: .public)")
            show(Toast(icon: "x", title: "Some pictures are still here", note: "Nothing else was deleted. Try again."))
            resumeSync()
            return
        }
        await workout?.standDown()
        // Signed out first: if the app is stopped halfway, whoever starts over here must not get this account.
        await emptying?()
        account = nil
        _ = await change { try await $0.deleteEverything() }.value
        if app.person == nil {
            // Once more, for anything that was saved or said while the rest was being deleted.
            try? await pictures.deleteAll()
            hideToast()
            sheet = nil
            workout?.silence()
            ExportFile.clean()
            #if FOOD_AI
            mealPhotos.deleteAll()
            settings.removeObject(forKey: ReadConsent.key)
            machines.putAllAway()
            settings.removeObject(forKey: MachineConsent.key)
            #endif
            workout = nil
            train = nil
            paths = [:]
            tab = .home
            // With others on this phone, one of them comes next instead of the welcome.
            await emptied?()
            if !closed {
                phase = .firstRun
            }
        } else {
            workout?.carryOn()
            resumeSync()
        }
    }

    /// Puts everything away for the next person. False when a set could not be saved: then nothing changed.
    /// `forGood` is for someone who is about to be deleted, so nothing is worth waiting for.
    func close(forGood: Bool = false) async -> Bool {
        while phase == .loading {
            try? await Task.sleep(for: .milliseconds(20))
        }
        if let workout {
            if forGood {
                await workout.standDown()
                workout.silence()
            } else if !(await workout.park()) {
                return false
            }
        }
        await stopSync()
        while let last = writes {
            _ = await last.value
            if writes == last {
                break
            }
        }
        closed = true
        sheet = nil
        hideToast()
        RestNotice.cancel()
        #if FOOD_AI
        machines.putAllAway()
        #endif
        try? store?.close()
        return true
    }

    // MARK: The account

    /// From here on what is logged belongs to this account. Throws when it already belongs to another one.
    /// True when what is here belonged to no account until now, so a sign-in that fails after this can be undone.
    func bind(_ account: Account, replacing old: Account?) async throws -> Bool {
        guard let store else {
            throw AccountProblem.unavailable
        }
        do {
            let isFirst = try await store.boundAccount() == nil
            if let old, old.id != account.id {
                try await store.unbindAccount()
            }
            try await store.bindAccount(id: account.id)
            return isFirst
        } catch StoreError.otherAccount {
            throw AccountProblem.otherAccount("")
        } catch {
            LaunchClock.log.error("account not bound: \(error.localizedDescription, privacy: .public)")
            throw AccountProblem.unavailable
        }
    }

    /// The account is gone, so what is here belongs to nobody but this phone.
    func unbind() async {
        do {
            try await store?.unbindAccount()
        } catch {
            LaunchClock.log.error("account not unbound: \(error.localizedDescription, privacy: .public)")
        }
    }

    func beginSync(as account: Account) {
        self.account = account
        if sync.isOn {
            // Signed in once more: a trip that was under way ended with the old sign-in.
            sync.now()
        } else {
            resumeSync()
        }
    }

    func endSync() async {
        account = nil
        await stopSync()
    }

    /// Nothing starts again until `resumeSync`, and a start that is under way is waited for.
    private func stopSync() async {
        syncHeld = true
        await syncStart?.value
        await sync.end()
    }

    private func resumeSync() {
        syncHeld = false
        startSync()
    }

    /// Runs once the app is up and there is a sign-in; the first pull waits for nothing on screen, and nothing waits for it.
    private func startSync() {
        guard phase == .ready, !closed, !syncHeld, !sync.isOn, let store, let account else {
            return
        }
        syncStart = Task {
            do {
                try await store.bindAccount(id: account.id)
            } catch {
                LaunchClock.log.error("sync not started: \(error.localizedDescription, privacy: .public)")
                return
            }
            // Signed out or put away in the meantime.
            guard self.account == account, !syncHeld, !sync.isOn else {
                return
            }
            sync.begin(store: store, transport: ServerSync(account: session))
            sync.now()
        }
    }

    private func synced(_ report: SyncReport?) async {
        guard !closed else {
            return
        }
        if report?.changed != false {
            // Whatever is still being read may be from before this.
            reloads.applied = reloads.started
            try? await reload()
        }
        if let report, report.replaced > 0 {
            show(Toast(icon: "cloud", title: "Updated from your account", note: "A newer change replaced one made on this phone."))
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
        sync.soon()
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
    case account
    case foodDay
    case foodTarget
    case weights
    case pictures
}

/// Settings that belong to a person on this phone, not to the training log.
struct Comfort: Codable, Equatable {
    var calm = false
    var largeText = false
    var restSound = true
    var restNotice = true

    static func load(from settings: UserDefaults) -> Comfort {
        guard let data = settings.data(forKey: "comfort"), let saved = try? JSONDecoder().decode(Comfort.self, from: data) else {
            return Comfort()
        }
        return saved
    }

    func save(in settings: UserDefaults) {
        settings.set(try? JSONEncoder().encode(self), forKey: "comfort")
    }
}

/// Where each person's switches are kept. The first one's stay where they were before there were several.
enum ProfileSettings {
    static func of(_ id: DeviceProfile.ID) -> UserDefaults {
        id == ProfileList.firstId ? .standard : UserDefaults(suiteName: suite(id)) ?? .standard
    }

    static func forget(_ id: DeviceProfile.ID) {
        guard id == ProfileList.firstId else {
            UserDefaults.standard.removePersistentDomain(forName: suite(id))
            return
        }
        var keys = ["comfort", "theme"]
        #if FOOD_AI
        keys += [ReadConsent.key, MachineConsent.key]
        #endif
        for key in keys {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private static func suite(_ id: DeviceProfile.ID) -> String {
        "profile.\(id)"
    }
}
