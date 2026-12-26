import Foundation
import Observation
import TempoCore

/// Keeps one person's workouts in step with their account: when the app opens, a moment after a change, and by hand.
/// Off until someone signs in. No screen ever waits for it.
@MainActor
@Observable
final class SyncModel {
    private(set) var isOn = false
    private(set) var isRunning = false
    /// Why the last try did not work; nil after one that did.
    private(set) var problem: AccountProblem?
    private(set) var status: SyncStatus?

    /// Called after every try, with nil when it stopped halfway: some of it may have been saved.
    @ObservationIgnored var arrived: ((SyncReport?) async -> Void)?
    @ObservationIgnored var signedOut: (() -> Void)?

    @ObservationIgnored private var store: Store?
    @ObservationIgnored private var engine: SyncEngine?
    @ObservationIgnored private var later: Task<Void, Never>?
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var again = false

    func begin(store: Store, transport: any SyncTransport) {
        self.store = store
        engine = SyncEngine(store: store, transport: transport)
        isOn = true
        problem = nil
        Task {
            status = try? await store.syncStatus()
        }
    }

    /// Stops, and waits for the write that is under way.
    func end() async {
        isOn = false
        engine = nil
        later?.cancel()
        later = nil
        again = false
        run?.cancel()
        await run?.value
        problem = nil
        status = nil
    }

    /// A few seconds after the last change, so a burst of edits goes in one trip.
    func soon() {
        guard isOn else {
            return
        }
        later?.cancel()
        later = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            // Most of what someone logs besides sets never leaves the phone, so it is no reason to call the server.
            guard !Task.isCancelled, let self, let store, (try? await store.syncStatus())?.pending != 0, !Task.isCancelled else {
                return
            }
            now()
        }
    }

    func sceneChanged(active: Bool) {
        if active {
            // Pulling down the notification list is not opening the app.
            let fresh = problem == nil && status?.lastSyncedAt.map { abs($0.timeIntervalSinceNow) < 20 } ?? false
            if !fresh {
                now()
            }
        } else if later != nil {
            // A phone is often locked right after the last set.
            now()
        }
    }

    func now() {
        guard isOn, let engine else {
            return
        }
        later?.cancel()
        later = nil
        guard run == nil else {
            again = true
            return
        }
        isRunning = true
        let grace = Grace("sync")
        run = Task {
            repeat {
                again = false
                await once(engine)
            } while again && isOn && problem == nil
            run = nil
            isRunning = false
            grace.end()
        }
    }

    private func once(_ engine: SyncEngine) async {
        do {
            let report = try await engine.sync(now: Date(), zone: .current)
            problem = nil
            await arrived?(report)
        } catch {
            guard isOn, !(error is CancellationError) else {
                return
            }
            let problem = (error as? AccountProblem) ?? .unavailable
            LaunchClock.log.error("sync failed: \(String(describing: type(of: error)), privacy: .public)")
            self.problem = problem
            await arrived?(nil)
            if problem == .signedOut {
                isOn = false
                signedOut?()
            }
        }
        if let store {
            status = try? await store.syncStatus()
        }
    }
}
