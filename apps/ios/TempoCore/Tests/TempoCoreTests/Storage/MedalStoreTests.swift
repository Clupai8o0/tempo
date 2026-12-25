import Foundation
import Testing
@testable import TempoCore

private typealias S = Lifts.Set

@Suite("Store: medals")
struct MedalStoreTests {
    private static func track(_ kind: MedalTrack, in snapshot: Snapshot) -> MedalProgress? {
        snapshot.medals.first { $0.track == kind }
    }

    @Test("Quiet, unfinished and deleted sessions and deleted sets do not count for lifts")
    func liftFilters() async throws {
        let store = try await Lifts.store()
        // Finished non-quiet session earns the 60 kg bench step (30, 40, 60); a zero-rep set does not count.
        try await Lifts.finish(store, Lifts.workout("ok", at: Lifts.day(2), [
            (Lifts.bench, [S(60, 5), S(100, 5), S(80, 0)]),
        ]))
        // Delete the 100 kg set so only 60 kg remains live.
        try await store.deleteSet(id: "ok-0-1", now: Fixed.now)
        // Quiet session does not count for lift medals.
        try await Lifts.finish(store, Lifts.workout("quiet", at: Lifts.day(4), quiet: true, [
            (Lifts.bench, [S(120, 5)]),
        ]))
        // Deleted session does not count.
        try await Lifts.finish(store, Lifts.workout("gone", at: Lifts.day(6), [
            (Lifts.bench, [S(140, 5)]),
        ]))
        try await store.deleteSession(id: "gone", now: Fixed.now)
        // Unfinished (open) session does not count.
        try await store.saveOpen(Lifts.workout("open", at: Lifts.day(8), [
            (Lifts.bench, [S(160, 5)]),
        ]), now: Lifts.day(8))

        let snap = try await Lifts.snapshot(store)
        let bench = try #require(Self.track(.bench, in: snap))
        #expect(bench.value == 60)
        #expect(bench.latest == 60)
        #expect(bench.days == Array(repeating: LocalDay("2026-03-02")!, count: 3))
    }

    @Test("Deleting a session takes its earned medal back")
    func deleteTakesMedalBack() async throws {
        let store = try await Lifts.store()
        try await Lifts.finish(store, Lifts.workout("s1", at: Lifts.day(3), [
            (Lifts.squat, [S(100, 5)]),
        ]))
        let before = try #require(Self.track(.squat, in: try await Lifts.snapshot(store)))
        #expect(before.latest == 100)

        try await store.deleteSession(id: "s1", now: Fixed.now)
        let after = try #require(Self.track(.squat, in: try await Lifts.snapshot(store)))
        #expect(after.value == 0)
        #expect(after.latest == nil)
        #expect(after.days.isEmpty)
    }

    @Test("Weigh-ins older than 400 days still count for check-in medals")
    func oldWeighInsCount() async throws {
        let store = try await Lifts.store()
        let zone = try Fixed.melbourne
        let now = try Fixed.at(2026, 3, 28, 12, in: zone)
        // Four distinct weeks in late 2024, all well over 400 days before March 2026.
        let oldDates = [
            try Fixed.at(2024, 11, 4, 8, in: zone),
            try Fixed.at(2024, 11, 11, 8, in: zone),
            try Fixed.at(2024, 11, 18, 8, in: zone),
            try Fixed.at(2024, 11, 25, 8, in: zone),
        ]
        for date in oldDates {
            try await store.addWeighIn(value: EnteredWeight(body: 75, unit: .kg), at: date, now: now, zone: zone)
        }
        let snap = try await Lifts.snapshot(store, at: now)
        #expect(snap.food.weighIns.isEmpty)
        let checkIns = try #require(Self.track(.checkIns, in: snap))
        #expect(checkIns.value == 4)
        #expect(checkIns.latest == 4)
        #expect(checkIns.days == [LocalDay("2024-11-25")!])
    }

    @Test("Clinician target and under-19 profile leave check-ins out of the snapshot")
    func checkInsSafeguards() async throws {
        let zone = try Fixed.melbourne
        let now = try Lifts.day(28, hour: 12)

        let clinicianStore = try await Lifts.store()
        try await clinicianStore.setTarget(kcal: 2000, byClinician: true, now: now, zone: zone)
        let clinicianSnap = try await Lifts.snapshot(clinicianStore, at: now)
        #expect(Self.track(.checkIns, in: clinicianSnap) == nil)

        let teenStore = try await Lifts.store()
        try await teenStore.saveBody(
            BodyProfile(sex: .average, birthYear: 2007, heightCm: 175, weightKg: 70, activity: 2), now: now
        )
        let teenSnap = try await Lifts.snapshot(teenStore, at: now)
        #expect(Self.track(.checkIns, in: teenSnap) == nil)
    }

    @Test("Medals use the person's unit and default to kg when there is no person")
    func personUnit() async throws {
        let empty = Store(database: try .inMemory(), catalogue: Lifts.catalogue)
        let emptySnap = try await Lifts.snapshot(empty)
        let emptySquat = try #require(Self.track(.squat, in: emptySnap))
        #expect(emptySquat.steps == MedalTrack.squat.steps(.kg))

        let store = try await Lifts.store()
        var person = Fixed.person()
        person.unit = .lb
        try await store.updatePerson(person, now: Fixed.now)
        try await Lifts.finish(store, Lifts.workout("lb1", at: Lifts.day(5), [
            (Lifts.bench, [S(EnteredWeight(value: 135, unit: .lb).kg, 5)]),
        ]))
        let snap = try await Lifts.snapshot(store)
        let bench = try #require(Self.track(.bench, in: snap))
        #expect(bench.steps == MedalTrack.bench.steps(.lb))
        #expect(bench.value == 135)
        #expect(bench.latest == 135)
    }
}
