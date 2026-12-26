import Foundation
import Testing
@testable import TempoCore

@Suite("Sync pages and overlapping calls", .serialized)
struct SyncPagingTests {
    @Test("130 workouts travel over three batches and a cancelled pull resumes at its last commit")
    func resume() async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let b = try await Phone(server)
        let item = #"{"date":"2026-03-02","lifts":{"bench":[{"w":60,"r":5}]}}"#
        let history = Array(repeating: item, count: 130).joined(separator: ",")
        let data = Data("{\"id\":\"past\",\"history\":[\(history)]}".utf8)
        try await a.store.importAndroid(data, now: Fixed.now, zone: Fixed.melbourne)
        let report = try await a.sync()
        #expect(report.sent == 260 && !report.changed)
        #expect(await server.pushes.map { $0.workouts.count } == [50, 50, 30])
        let (started, signal) = AsyncStream<Void>.makeStream()
        await server.duringPull { after in
            if after > 0 {
                signal.finish()
                try await Task.sleep(for: .seconds(30))
            }
        }
        let task = Task {
            defer { signal.finish() }
            return try await b.sync()
        }
        for await _ in started {}
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try await Lifts.snapshot(b.store).sessions.count == 50)
        #expect(try await b.store.syncStatus().lastSyncedAt == nil)
        let cursor = try await b.store.syncStart().cursor
        #expect(cursor == 100)
        await server.duringPull { _ in }
        #expect(try await b.sync().received == 160)
        #expect(await server.pulls.suffix(3) == [100, 100, 200])
        #expect(try await Lifts.snapshot(b.store).sessions.count == 130)
        #expect(try await b.store.syncStatus().pending == 0)
        try await Lifts.matchesRebuild(b.store)
    }

    @Test("Two callers share a single push even across engines for the same log", arguments: [true, false])
    func overlap(recreate: Bool) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        try await Lifts.finish(phone.store, phone.workout())
        await server.duringPull { after in
            if after == 0 {
                try await Task.sleep(for: .milliseconds(50))
            }
        }
        let reopened = Store(database: try AppDatabase(phone.store.database.writer), catalogue: phone.store.catalogue)
        let engine = recreate ? SyncEngine(store: reopened, transport: server) : phone.engine
        async let first = phone.sync()
        async let second = engine.sync(now: Fixed.now, zone: Fixed.melbourne)
        let reports = try await [first, second]
        #expect(reports[0] == reports[1] && reports[0].sent == 2)
        #expect(await server.pushes.count == 1)
        // A push receipt cannot advance the pull cursor past another writer.
        #expect(await server.pulls == [0, 0])
    }

    @Test("Moves are drained first and a batch boundary never splits a workout")
    func limits() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        try await phone.store.write(now: Fixed.now) { write in
            for i in 1...201 {
                let id = write.newId()
                let slug = "custom-\(id)"
                let move = Move(slug: slug, name: "Sled \(i)", muscle: "Legs", equipment: "Machine", reps: 5, baseKg: 10)
                try write.put(CustomMoveRow(id: id, slug: slug, move: move))
            }
        }
        try await Lifts.finish(phone.store, phone.workout(count: 520))
        try await Lifts.finish(phone.store, phone.workout(count: 481))
        let report = try await phone.sync()
        #expect(report.sent == 1204 && report.refused == 0)
        let pushes = await server.pushes
        #expect(pushes.map { $0.moves.count } == [200, 1, 0])
        #expect(pushes.map { $0.workouts.count } == [0, 1, 1])
        #expect(pushes.flatMap(\.workouts).map { $0.sets.count } == [520, 481])
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("Cancelling the first caller leaves the second one running")
    func cancelOne() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let (started, signal) = AsyncStream<Void>.makeStream()
        await server.duringPull { _ in
            signal.finish()
            try await Task.sleep(for: .milliseconds(80))
        }
        let first = Task {
            defer { signal.finish() }
            return try await phone.sync()
        }
        for await _ in started {}
        let cancel = Task {
            try await Task.sleep(for: .milliseconds(20))
            first.cancel()
        }
        let report = try await phone.sync()
        try await cancel.value
        await #expect(throws: CancellationError.self) { try await first.value }
        #expect(report == SyncReport())
        #expect(await server.pulls.count == 1)
    }

    @Test("Deleting one unsent set can make a previously oversized workout fit")
    func resize() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout(count: 1001)
        try await Lifts.finish(phone.store, workout)
        #expect(try await phone.sync().refused == 1002)
        #expect(await server.pushes.isEmpty)
        try await phone.store.deleteSet(id: workout.blocks[0].sets[0].id, now: Fixed.now)
        #expect(try await phone.sync().sent == 1001)
        #expect(try await phone.store.syncStatus().refused == 0)
        #expect(await server.pushes.first?.workouts.first?.sets.count == 1000)
    }
}
