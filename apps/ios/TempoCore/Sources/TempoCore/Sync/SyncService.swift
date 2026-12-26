import Foundation
import Synchronization

public protocol SyncTransport: Sendable {
    func pull(after: Int64, limit: Int) async throws -> SyncPage
    func push(_ body: SyncPush) async throws -> SyncPushResult
}

public struct SyncReport: Sendable, Equatable {
    public internal(set) var changed = false
    public internal(set) var sent = 0
    public internal(set) var received = 0
    public internal(set) var replaced = 0
    public internal(set) var refused = 0

    mutating func add(_ other: Self) {
        changed = changed || other.changed
        sent += other.sent
        received += other.received
        replaced += other.replaced
        refused += other.refused
    }
}

public actor SyncEngine {
    private let store: Store
    private let transport: any SyncTransport
    private var account: String?

    public init(store: Store, transport: any SyncTransport) {
        self.store = store
        self.transport = transport
    }

    public func sync(now: Date, zone: TimeZone) async throws -> SyncReport {
        try Task.checkCancellation()
        let binding = try await store.syncStart().binding
        if let account, account != binding.account {
            throw StoreError.otherAccount
        }
        account = binding.account
        let runs = SyncRuns.shared(for: binding)
        return try await runs.sync(store, transport, binding: binding, now: now, zone: zone)
    }
}

// Recreating the app's engine must not start a second push against the same dirty counters.
private actor SyncRuns {
    // The binding survives database reopens. Keep no profile alive after its last caller.
    private struct Entry: Sendable {
        weak var runs: SyncRuns?
    }
    private static let active = Mutex<[SyncBinding: Entry]>([:])

    static func shared(for binding: SyncBinding) -> SyncRuns {
        active.withLock { entries in
            if let runs = entries[binding]?.runs {
                return runs
            }
            entries = entries.filter { $0.value.runs != nil }
            let runs = SyncRuns()
            entries[binding] = Entry(runs: runs)
            return runs
        }
    }

    private var running: Task<Void, Never>?
    private var callers: [UUID: CheckedContinuation<SyncReport, Error>] = [:]
    private var draining: [UUID: CheckedContinuation<Void, Error>] = [:]
    private var joined = false

    func sync(
        _ store: Store, _ transport: any SyncTransport, binding: SyncBinding, now: Date, zone: TimeZone
    ) async throws -> SyncReport {
        let id = UUID()
        return try await withTaskCancellationHandler {
            while running?.isCancelled == true {
                try Task.checkCancellation()
                try await withCheckedThrowingContinuation { draining[id] = $0 }
            }
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                callers[id] = continuation
                if running != nil {
                    joined = true
                    return
                }
                running = Task {
                    do {
                        let report = try await run(store, transport, binding: binding, now: now, zone: zone)
                        finish(.success(report))
                    } catch {
                        finish(.failure(error))
                    }
                }
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
    }

    private func cancel(_ id: UUID) {
        draining.removeValue(forKey: id)?.resume(throwing: CancellationError())
        guard let caller = callers.removeValue(forKey: id) else {
            return
        }
        if callers.isEmpty {
            running?.cancel()
        }
        caller.resume(throwing: CancellationError())
    }

    private func finish(_ result: Result<SyncReport, Error>) {
        running = nil
        for waiter in draining.values {
            waiter.resume()
        }
        draining.removeAll()
        for caller in callers.values {
            caller.resume(with: result)
        }
        callers.removeAll()
    }

    private func run(
        _ store: Store, _ transport: any SyncTransport, binding: SyncBinding, now: Date, zone: TimeZone
    ) async throws -> SyncReport {
        let start = try await store.syncStart()
        guard start.binding == binding else {
            throw StoreError.otherAccount
        }
        try await store.forgetAttempts(binding: binding, now: now)
        var cursor = start.cursor
        var report = SyncReport()
        var conflicts: Set<SyncKey> = []
        var repeated = false
        // Leave room for the whole first upload even if each workout fills its own batch.
        let limit = max(100, try await store.syncStatus().pending + 1)
        for round in 0...limit {
            while true {
                try Task.checkCancellation()
                let page = try await transport.pull(after: cursor, limit: 50)
                try Task.checkCancellation()
                guard page.next >= cursor, !page.more || page.next > cursor else {
                    throw StoreError.corrupt("sync cursor")
                }
                report.add(try await store.applyPage(page, binding: binding, now: now, zone: zone))
                cursor = page.next
                if !page.more {
                    break
                }
            }
            if repeated || round == limit {
                break
            }
            var batch: SyncBatch
            repeat {
                try Task.checkCancellation()
                joined = false
                batch = try await store.collectPush(binding: binding, now: now)
                report.refused += batch.refused
                // A caller may have saved something just as we checked the queue.
            } while joined && batch.versions.isEmpty
            if batch.versions.isEmpty {
                return report
            }
            let reply = try await transport.push(batch.body)
            let applied = try await store.applyResults(reply, batch: batch, binding: binding, now: now)
            report.add(applied)
            for result in reply.results where result.status == .conflict {
                if !conflicts.insert(SyncKey(result.kind, result.id)).inserted {
                    repeated = true
                }
            }
        }
        return report
    }
}
