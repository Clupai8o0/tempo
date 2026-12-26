import Foundation
import GRDB
import Testing
@testable import TempoCore

@Suite("Phone sync", .serialized)
struct SyncTests {
    @Test("First sign-in sends the log, then two phones converge without sending their plans")
    func firstSignIn() async throws {
        let server = SyncServer()
        let a = try await Phone(server, bind: false)
        let b = try await Phone(server)
        let now = try Fixed.now
        let workout = try a.workout(count: 2)
        try await Lifts.finish(a.store, workout)
        let backup = Data(#"{"id":"old","history":[{"date":"2025-02-03","sets":8,"volume":1234.125}]}"#.utf8)
        try await a.store.importAndroid(backup, now: now, zone: Fixed.melbourne)
        try await a.store.savePlan(Plan(id: "local-plan", name: "Push", items: []), now: now)
        try await a.store.bindAccount(id: "sam")
        #expect(try await a.store.syncStatus().pending == 4)
        let first = try await a.sync()
        #expect(first.sent == 4 && !first.changed && first.received == 0)
        #expect(try await a.store.syncStatus().lastSyncedAt == now)
        try await a.store.bindAccount(id: "sam")
        #expect(try await a.store.syncStatus().pending == 0)
        let received = try await b.sync()
        #expect(received.received == 4 && received.changed && received.sent == 0)
        let other = try await Lifts.snapshot(b.store)
        #expect(other.sessions.map(\.sets) == [8, 2])
        #expect(other.sessions.map(\.volumeKg) == [1234.125, 600])
        #expect(other.plans.isEmpty && other.sessions.last?.planId == nil && other.sessions.last?.planName == "Push")
        #expect(try await b.sync() == SyncReport())

        let set = workout.blocks[0].sets[1].id
        try await b.fix(set, kg: 61.235)
        #expect(try await b.sync().sent == 1)
        let pushed = try #require(await server.pushes.last?.workouts.first)
        #expect(pushed.session == nil && pushed.sets.count == 1)
        #expect(pushed.sets.first?.values.setNumber == 2)
        #expect(pushed.sets.first?.baseRev != nil)
        try await b.store.setFeel(session: workout.id, feel: "Easy", now: now)
        try await b.sync()
        #expect(try await a.sync().received == 2)
        let updated = try await Lifts.snapshot(a.store)
        #expect(updated.sessions.last?.planId == "local-plan" && updated.sessions.last?.feel == "Easy")
        #expect(updated.sessions.last?.volumeKg == 606.175)
        let local = try await a.store.session(id: workout.id)
        #expect(try await b.store.session(id: workout.id) == local)
        let row = try await a.store.read { try SessionRecord.fetchOne($0, key: workout.id) }
        #expect(row?.createdAt == now.epochMilliseconds + 1_800_000 && row?.ownerId == "person-1")
        try await Lifts.matchesRebuild(a.store)
    }

    @Test("Chat workouts fill missing wall times, keep holds and snap ratings")
    func chat() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let start = try Fixed.at(2026, 3, 10, 23, 59, in: Fixed.melbourne).epochMilliseconds
        let session = SyncSession(id: workout.id, startedAt: start, endedAt: start + 120_000, source: "backfill")
        let set = SyncSet(
            id: workout.blocks[0].sets[0].id, exercise: Lifts.plank, block: 0, seq: 1, doneAt: start + 120_000,
            weightKg: 0, reps: 3, holdSeconds: 45, rpe: 7.4
        )
        await server.chat(session, [set])
        let report = try await phone.sync()
        #expect(report.changed && report.received == 2 && report.sent == 0)
        let snapshot = try await Lifts.snapshot(phone.store)
        let row = try #require(snapshot.sessions.first)
        #expect(row.localDay == LocalDay("2026-03-10") && row.localHour == 23)
        #expect(row.sets == 1 && row.reps == 0 && snapshot.lifts[Lifts.plank]?.record.longestHoldSeconds == 45)
        let saved = try await phone.store.read { try SetRecord.fetchOne($0, key: set.id) }
        #expect(saved?.reps == nil && saved?.holdSeconds == 45 && saved?.rpe == 7.5)
        #expect(saved?.localDay == "2026-03-11")
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("A competing edit before or during a push wins once", arguments: [true, false])
    func conflict(duringPush: Bool) async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let workout = try a.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(a.store, workout)
        try await a.sync()
        try await a.fix(set, kg: 90)
        if duringPush {
            await server.duringPush {
                try await server.editSet(workout.id, set) { $0.weightKg = 70 }
            }
        } else {
            try await server.editSet(workout.id, set) { $0.weightKg = 70 }
        }
        let report = try await a.sync()
        #expect(report.replaced == 1 && report.changed && report.sent == 0)
        #expect(try await a.store.session(id: workout.id).first?.fact.weightKg == 70)
        #expect(try await a.store.syncStatus().pending == 0)
        #expect(try await a.sync() == SyncReport())
    }

    @Test("A lost insert reply preserves newer edits and a retry makes no duplicate", arguments: [true, false])
    func lostReply(edit: Bool) async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let workout = try a.workout(kg: 61.23500000000001)
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(a.store, workout)
        await server.loseNextReply()
        await #expect(throws: SyncServer.Failure.lostReply) { try await a.sync() }
        #expect(try await a.store.syncStatus().pending == 2)
        #expect(try await a.store.syncStatus().lastSyncedAt == nil)
        if edit {
            try await a.fix(set, kg: 77.125)
        }
        let retry = try await a.sync()
        #expect(!retry.changed && retry.replaced == 0 && retry.sent == 2)
        #expect(try await a.store.syncStatus().pending == 0)
        let b = try await Phone(server)
        try await b.sync()
        let rows = try await b.store.session(id: workout.id)
        #expect(rows.count == 1 && rows.first?.fact.weightKg == (edit ? 77.125 : 61.235))
        #expect(await server.pushes.count == 2)
    }

    @Test("A remote undo to a previously acknowledged weight is a real conflict")
    func previousWeight() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await server.editSet(workout.id, set) { $0.weightKg = 70 }
        try await phone.sync()
        try await phone.fix(set, kg: 90)
        try await server.editSet(workout.id, set) { $0.weightKg = 60 }
        let report = try await phone.sync()
        #expect(report.replaced == 1 && report.sent == 0)
        #expect(try await phone.store.session(id: workout.id).first?.fact.weightKg == 60)
    }

    @Test("Deletes and undo propagate in both directions")
    func undo() async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let b = try await Phone(server)
        let workout = try a.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(a.store, workout)
        try await a.sync()
        try await b.sync()
        try await a.store.deleteSession(id: workout.id, now: Fixed.now)
        #expect(try await a.sync().sent == 2)
        try await b.sync()
        #expect(try await Lifts.snapshot(b.store).sessions.isEmpty)
        try await b.store.write(now: Fixed.now) { write in
            try write.setDeleted(SessionRecord.self, id: workout.id, false)
            try write.setDeleted(SetRecord.self, id: set, false)
            try Cache.rebuild(write.db, b.store.catalogue)
        }
        #expect(try await b.sync().sent == 2)
        try await a.sync()
        #expect(try await Lifts.snapshot(a.store).sessions.count == 1)
        // Chat changes just the last set. The session revision does not move.
        for deleted in [true, false] {
            try await server.editSet(workout.id, set) { $0.deleted = deleted }
            let report = try await a.sync()
            #expect(report.changed && report.sent == 0)
            #expect(try await Lifts.snapshot(a.store).sessions.isEmpty == deleted)
            #expect(try await a.store.syncStatus().pending == 0)
        }
    }

    @Test("An unsent deletion stays local, including the sets")
    func deleteBeforePush() async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let workout = try a.workout()
        try await Lifts.finish(a.store, workout)
        try await a.store.deleteSession(id: workout.id, now: Fixed.now)
        #expect(try await a.sync() == SyncReport())
        #expect(try await a.store.syncStatus().pending == 0)
        #expect(await server.pushes.isEmpty)
    }

    @Test("A never-sent set does not take a number from the surviving first set")
    func skippedNumber() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout(count: 2)
        try await Lifts.finish(phone.store, workout)
        try await phone.store.deleteSet(id: workout.blocks[0].sets[0].id, now: Fixed.now)
        #expect(try await phone.sync().sent == 2)
        let sets = try #require(await server.pushes.first?.workouts.first?.sets)
        #expect(sets.map(\.values.setNumber) == [1])
    }

    @Test("A timed-out push can commit after another attempt", arguments: [true, false])
    func lateCommit(secondTimeout: Bool) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.fix(set, kg: 70)
        await server.duringPush { throw SyncServer.Failure.lostReply }
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        let delayed = try #require(await server.pushes.last)
        try await phone.fix(set, kg: 80)
        if secondTimeout {
            await server.duringPush { throw SyncServer.Failure.lostReply }
            await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
            _ = try await server.push(delayed)
        } else {
            await server.duringPush { _ = try await server.push(delayed) }
        }
        let report = try await phone.sync()
        #expect(report.sent == 1 && report.replaced == 0)
        #expect(try await phone.store.session(id: workout.id).first?.fact.weightKg == 80)
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("A lost session reply followed by deletion of its only set leaves no empty workout")
    func lostSessionReply() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.store.setFeel(session: workout.id, feel: "Easy", now: Fixed.now)
        await server.loseNextReply()
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        try await server.editSet(workout.id, workout.blocks[0].sets[0].id) { $0.deleted = true }
        try await phone.sync()
        #expect(try await Lifts.snapshot(phone.store).sessions.isEmpty)
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("A late session edit cannot push an empty workout's local deletion", arguments: [false, true])
    func lateSession(deletion: Bool) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        if deletion {
            try await phone.store.write(now: Fixed.now) {
                try $0.setDeleted(SessionRecord.self, id: workout.id, true)
            }
        } else {
            try await phone.store.setFeel(session: workout.id, feel: "Easy", now: Fixed.now)
        }
        await server.duringPush { throw SyncServer.Failure.lostReply }
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        let delayed = try #require(await server.pushes.last)
        if deletion {
            try await phone.store.write(now: Fixed.now) {
                try $0.setDeleted(SessionRecord.self, id: workout.id, false)
            }
        }
        try await phone.store.setFeel(session: workout.id, feel: nil, now: Fixed.now)
        try await phone.sync()
        try await server.editSet(workout.id, set) { $0.deleted = true }
        try await phone.sync()
        _ = try await server.push(delayed)
        #expect(try await phone.sync().sent == 1)
        let correction = try #require(await server.pushes.last?.workouts.first?.session?.values)
        #expect(!correction.deleted && correction.feel == nil)
        #expect(try await Lifts.snapshot(phone.store).sessions.isEmpty)
        try await server.editSet(workout.id, set) { $0.deleted = false }
        try await phone.sync()
        let restored = try #require(try await Lifts.snapshot(phone.store).sessions.first)
        #expect(restored.feel == nil)
    }

    @Test("Undo to the original weight survives a late commit after a no-op acknowledgement")
    func lateUndo() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        for kg in [70.0, 80.0] {
            try await phone.fix(set, kg: kg)
            await server.duringPush { throw SyncServer.Failure.lostReply }
            await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        }
        let delayed = await server.pushes[1]
        try await phone.fix(set, kg: 60)
        #expect(try await phone.sync().sent == 1)
        #expect(try await phone.store.syncStatus().pending == 0)
        _ = try await server.push(delayed)
        let report = try await phone.sync()
        #expect(report.sent == 1 && report.replaced == 0 && !report.changed)
        let other = try await Phone(server)
        try await other.sync()
        #expect(try await other.store.session(id: workout.id).first?.fact.weightKg == 60)
    }

    @Test("An edit in flight survives acknowledgement and is sent in the next batch")
    func editDuringPush() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        await server.duringPush {
            try await phone.fix(set, kg: 75)
        }
        let report = try await phone.sync()
        #expect(report.sent == 3 && report.replaced == 0 && !report.changed)
        let pushes = await server.pushes
        #expect(pushes.count == 2)
        #expect(pushes.last?.workouts.first?.sets.first?.values.weightKg == 75)
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("Rejected rows wait for edits, bad ids stay local, and endless conflicts stop")
    func refusals() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout("not-in-catalogue")
        try await Lifts.finish(phone.store, workout)
        try await Lifts.finish(phone.store, Lifts.workout("invalid", at: Fixed.now, [(Lifts.bench, [Lifts.Set(60, 5)])]))
        let report = try await phone.sync()
        #expect(report.refused == 3 && report.sent == 1)
        #expect(try await phone.store.syncStatus().refused == 3)
        #expect(try await phone.sync().refused == 0)
        #expect(await server.pushes.count == 1)
        try await phone.fix(workout.blocks[0].sets[0].id, kg: 50)
        #expect(try await phone.sync().refused == 1)
        await server.conflictForever()
        try await phone.store.setFeel(session: workout.id, feel: "Good", now: Fixed.now)
        try await phone.sync()
        #expect(await server.pushes.count == 4)
        #expect(try await phone.store.syncStatus().pending == 1)
    }

    @Test("An open workout is neither pushed nor overwritten and leaving it clears its marks")
    func open() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        try await phone.store.saveOpen(workout, now: Fixed.now)
        let session = SyncSession(id: workout.id, startedAt: 1000, endedAt: 2000, source: "import", legacySets: 3)
        await server.chat(session, [])
        #expect(try await phone.sync() == SyncReport())
        #expect(await server.pushes.isEmpty)
        #expect(try await Lifts.snapshot(phone.store).open == workout)
        #expect(try await phone.store.syncStatus().pending == 2)
        try await phone.store.leaveOpen(id: workout.id, now: Fixed.now)
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("An own move reaches replay before its sets are judged")
    func ownMove() async throws {
        let server = SyncServer()
        let a = try await Phone(server)
        let b = try await Phone(server)
        let move = Move(
            slug: "", name: "Sled", muscle: "Legs", equipment: "Machine", reps: 5,
            baseKg: 10, assisted: true, cues: ["Low"], seated: true
        )
        let saved = try await a.store.saveCustomMove(move, now: Fixed.now)
        try await Lifts.finish(a.store, a.workout(saved.slug, kg: 30))
        #expect(try await a.sync().sent == 3)
        #expect(try await b.sync().received == 3)
        let app = try await Lifts.snapshot(b.store)
        #expect(app.customMoves == [saved])
        #expect(app.sessions.first?.volumeKg == 0 && app.lifts[saved.slug]?.record.count == 1)
        #expect(try await b.store.syncStatus().pending == 0)
        try await Lifts.matchesRebuild(b.store)
    }

    @Test("A note the server cannot take holds its workout back until it is shortened")
    func overlong() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let long = try phone.workout(count: 2)
        let fine = try phone.workout()
        try await Lifts.finish(phone.store, long)
        try await Lifts.finish(phone.store, fine)
        try await note(phone, long.id, String(repeating: "x", count: 100_001))
        let first = try await phone.sync()
        #expect(first.sent == 2 && first.refused == 3)
        #expect(await server.pushes.flatMap(\.workouts).map(\.id) == [fine.id])
        try await note(phone, long.id, "Short")
        #expect(try await phone.sync().sent == 3)
        #expect(try await phone.store.syncStatus().refused == 0)
    }

    @Test("A move deleted before it was ever sent still takes its sets along", arguments: [true, false])
    func deletedMove(before: Bool) async throws {
        let server = SyncServer()
        let a = try await Phone(server, bind: !before)
        let b = try await Phone(server)
        let move = try await a.store.saveCustomMove(sled(), now: Fixed.now)
        if before {
            try await Lifts.finish(a.store, a.workout(move.slug, kg: 30))
        }
        try await a.store.deleteCustomMove(slug: move.slug, now: Fixed.now)
        if before {
            try await a.store.bindAccount(id: "sam")
        }
        #expect(try await a.sync().sent == (before ? 3 : 1))
        if !before {
            // A plan can still hold it.
            try await Lifts.finish(a.store, a.workout(move.slug, kg: 30))
            #expect(try await a.sync().sent == 2)
        }
        #expect(try await a.store.syncStatus().refused == 0)
        try await b.sync()
        let app = try await Lifts.snapshot(b.store)
        #expect(app.customMoves.isEmpty && app.sessions.map(\.sets) == [1])
        #expect(try await b.store.syncStatus().pending == 0)
    }

    @Test("Sets refused for their move go once the move does")
    func correctedMove() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        var move = try await phone.store.saveCustomMove(sled(String(repeating: "x", count: 5001)), now: Fixed.now)
        try await Lifts.finish(phone.store, phone.workout(move.slug))
        let first = try await phone.sync()
        #expect(first.sent == 1 && first.refused == 2)
        move.fullName = "Sled"
        _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
        #expect(try await phone.sync().sent == 2)
        #expect(try await phone.store.syncStatus().refused == 0)
    }

    @Test("A workout logged set by set in a chat grows longer on the phone")
    func liveChat() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout(count: 2)
        let start = try Fixed.now.epochMilliseconds
        let sets = workout.blocks[0].sets.enumerated().map { i, set in
            SyncSet(
                id: set.id, exercise: Lifts.bench, block: 0, seq: i + 1, doneAt: start + Int64(i) * 1_200_000,
                weightKg: 60, reps: 5
            )
        }
        await server.chat(SyncSession(id: workout.id, startedAt: start, endedAt: start, source: "live"), [sets[0]])
        try await phone.sync()
        await server.chatSet(workout.id, sets[1])
        #expect(try await phone.sync().received == 2)
        #expect(try await phone.store.read { try SessionRecord.fetchOne($0, key: workout.id)?.endedAt } == start + 1_200_000)
        #expect(try await phone.sync() == SyncReport())
        #expect(await server.pushes.isEmpty)
    }

    @Test("A title typed in a chat during a push that changes nothing still arrives")
    func renamedDuringPush() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.store.setFeel(session: workout.id, feel: "Good", now: Fixed.now)
        try await phone.store.setFeel(session: workout.id, feel: nil, now: Fixed.now)
        await server.duringPush { await server.rename(workout.id, "Renamed") }
        try await phone.sync()
        #expect(try await Lifts.snapshot(phone.store).sessions.first?.planName == "Renamed")
        #expect(try await phone.store.syncStatus().pending == 0)
    }

    @Test("A push that timed out long ago no longer passes for a chat's correction", arguments: [1.0, 3600])
    func oldAttempt(later: TimeInterval) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.fix(set, kg: 70)
        await server.duringPush { throw SyncServer.Failure.lostReply }
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        try await phone.fix(set, kg: 60)
        try await phone.sync()
        try await server.editSet(workout.id, set) { $0.weightKg = 70 }
        try await phone.engine.sync(now: Fixed.now.addingTimeInterval(later), zone: Fixed.melbourne)
        // Straight after the undo it is taken for the late push, and the undo wins.
        #expect(try await phone.store.session(id: workout.id).first?.fact.weightKg == (later > 600 ? 70 : 60))
    }

    @Test("An attempt from an hour ago is forgotten even when the row was edited since")
    func oldAttemptThenEdit() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.fix(set, kg: 70)
        await server.duringPush { throw SyncServer.Failure.lostReply }
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        try await phone.fix(set, kg: 60)
        try await phone.sync()
        try await phone.fix(set, kg: 80)
        try await server.editSet(workout.id, set) { $0.weightKg = 70 }
        let report = try await phone.engine.sync(now: Fixed.now.addingTimeInterval(3600), zone: Fixed.melbourne)
        #expect(report.replaced == 1 && report.sent == 0)
        #expect(try await phone.store.session(id: workout.id).first?.fact.weightKg == 70)
    }

    @Test("A second lost push does not make the first one count for longer", arguments: [720.0, 500])
    func oldAttemptThenAnother(later: TimeInterval) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        let set = workout.blocks[0].sets[0].id
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        for (kg, wait) in [(70.0, 0.0), (80, 300)] {
            let now = try Fixed.now.addingTimeInterval(wait)
            try await phone.fix(set, kg: kg)
            await server.duringPush { throw SyncServer.Failure.lostReply }
            await #expect(throws: SyncServer.Failure.lostReply) {
                try await phone.engine.sync(now: now, zone: Fixed.melbourne)
            }
            try await phone.fix(set, kg: 60)
            try await phone.engine.sync(now: now, zone: Fixed.melbourne)
        }
        try await server.editSet(workout.id, set) { $0.weightKg = 70 }
        try await phone.engine.sync(now: Fixed.now.addingTimeInterval(later), zone: Fixed.melbourne)
        #expect(try await phone.store.session(id: workout.id).first?.fact.weightKg == (later > 600 ? 70 : 60))
    }

    @Test("A chat's extra set brings the new end and leaves the phone's feel alone", arguments: [true, false])
    func liveChatDuringEdit(lost: Bool) async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await phone.store.setFeel(session: workout.id, feel: "Easy", now: Fixed.now)
        if lost {
            await server.loseNextReply()
            await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        }
        try await phone.store.setFeel(session: workout.id, feel: lost ? "Hard" : nil, now: Fixed.now)
        let end = try Fixed.now.epochMilliseconds + 7_200_000
        await server.chatSet(workout.id, SyncSet(
            id: phone.store.newId(now: try Fixed.now), exercise: Lifts.bench, block: 0, seq: 9, doneAt: end, weightKg: 60, reps: 5
        ))
        #expect(try await phone.sync().replaced == 0)
        let saved = try await phone.store.read { try SessionRecord.fetchOne($0, key: workout.id) }
        #expect(saved?.endedAt == end && saved?.feel == (lost ? "Hard" : nil))
        #expect(await server.pushes.last?.workouts.first?.session?.values.feel == (lost ? "Hard" : nil))
        #expect(try await phone.store.syncStatus().pending == 0)
        #expect(try await phone.sync() == SyncReport())
    }

    @Test("A chat's set does not bring back a workout whose deletion the server could not take")
    func refusedDeletion() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let workout = try phone.workout()
        try await Lifts.finish(phone.store, workout)
        try await phone.sync()
        try await note(phone, workout.id, String(repeating: "x", count: 100_001))
        try await phone.store.deleteSession(id: workout.id, now: Fixed.now)
        #expect(try await phone.sync().refused == 2)
        await server.chatSet(workout.id, SyncSet(
            id: phone.store.newId(now: try Fixed.now), exercise: Lifts.bench, block: 0, seq: 9,
            doneAt: try Fixed.now.epochMilliseconds + 7_200_000, weightKg: 60, reps: 5
        ))
        try await phone.sync()
        #expect(try await Lifts.snapshot(phone.store).sessions.isEmpty)
    }

    @Test("A name too long to send does not forget a push that may still be saved")
    func lateMoveAfterOverlong() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        var move = try await phone.store.saveCustomMove(sled(), now: Fixed.now)
        try await phone.sync()
        for name in ["Late", "Sled"] {
            move.fullName = name
            _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
            if name == "Late" {
                await server.duringPush { throw SyncServer.Failure.lostReply }
                await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
            } else {
                try await phone.sync()
            }
        }
        move.fullName = String(repeating: "x", count: 5001)
        _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
        #expect(try await phone.sync().refused == 1)
        move.fullName = "Right"
        _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
        await server.renameMove("Late")
        #expect(try await phone.sync().sent == 1)
        #expect(await server.pushes.last?.moves.first?.values.name == "Right")
    }

    @Test("Refused sets also go when their move comes back renamed by a chat")
    func correctedMoveRenamed() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        var move = try await phone.store.saveCustomMove(sled(String(repeating: "x", count: 5001)), now: Fixed.now)
        try await Lifts.finish(phone.store, phone.workout(move.slug))
        try await phone.sync()
        move.fullName = "Sled"
        _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
        await server.loseNextReply()
        await #expect(throws: SyncServer.Failure.lostReply) { try await phone.sync() }
        await server.renameMove("Heavy sled")
        #expect(try await phone.sync().sent == 1)
        #expect(try await phone.store.syncStatus().refused == 0)
    }

    @Test("A bare move from an old backup is sent as one the server knows")
    func bareMove() async throws {
        let server = SyncServer()
        let phone = try await Phone(server)
        let move = Move(slug: "", name: "", muscle: "", equipment: "", reps: 5, baseKg: 10)
        _ = try await phone.store.saveCustomMove(move, now: Fixed.now)
        #expect(try await phone.sync().sent == 1)
        let sent = try #require(await server.pushes.first?.moves.first?.values)
        #expect(sent.name == "Own move" && sent.muscle == "Core" && sent.equipment == "Other")
        #expect(try await phone.sync() == SyncReport())
    }

    private func sled(_ name: String = "Sled") -> Move {
        Move(slug: "", name: name, muscle: "Legs", equipment: "Machine", reps: 5, baseKg: 10)
    }

    private func note(_ phone: Phone, _ session: String, _ text: String) async throws {
        try await phone.store.write(now: Fixed.now) {
            try $0.db.execute(sql: "UPDATE session SET notes = ? WHERE id = ?", arguments: [text, session])
        }
    }
}
