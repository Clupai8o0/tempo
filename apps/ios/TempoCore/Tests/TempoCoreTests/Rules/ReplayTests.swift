import Testing
@testable import TempoCore

@Suite("Replay fixtures")
struct ReplayTests {
    struct Input: Decodable, Sendable {
        struct Session: Decodable, Sendable {
            let id: String
            let local_day: LocalDay
            let started_at: Int64
            let quiet: Bool
            let sets: [RuleFixtures.Set]
        }

        let moves: [MoveTraits]
        let sessions: [Session]
    }

    struct Output: Decodable, Sendable {
        let set_kinds: [String: [String]]
        let records: [String: LiftRecord]
        let heaviest: [String: Double]
        let totals: ReplayTotals
        let session_totals: [String: SessionTotals]
    }

    @Test func replay() throws {
        for c in try RuleFixtures.cases("replay.json", Input.self, Output.self, count: 48) {
            let sessions = try c.input.sessions.map { s in
                ReplaySession(
                    id: s.id, localDay: s.local_day, startedAt: s.started_at, quiet: s.quiet,
                    sets: try s.sets.map {
                        ReplaySet(id: try #require($0.id), exercise: try #require($0.exercise), seq: try #require($0.seq), fact: $0.fact)
                    }
                )
            }
            let got = Replay.run(sessions: sessions, moves: RuleFixtures.bySlug(c.input.moves))
            #expect(got.setKinds.mapValues(RuleFixtures.names) == c.out.set_kinds, "\(c.name)")
            #expect(got.records.count == c.out.records.count, "\(c.name)")
            for (exercise, record) in c.out.records {
                #expect(RuleFixtures.same(got.records[exercise], record), "\(c.name) \(exercise)")
            }
            #expect(RuleFixtures.close(got.heaviest, c.out.heaviest), "\(c.name)")
            let a = got.totals
            let b = c.out.totals
            #expect(a.sessions == b.sessions && a.sets == b.sets && a.reps == b.reps && a.records == b.records, "\(c.name)")
            #expect(RuleFixtures.close(a.volumeKg, b.volumeKg), "\(c.name)")
            #expect(got.sessionTotals.count == c.out.session_totals.count, "\(c.name)")
            for (id, want) in c.out.session_totals {
                let have = got.sessionTotals[id]
                #expect(have?.sets == want.sets && have?.reps == want.reps && have?.records == want.records, "\(c.name) \(id)")
                #expect(RuleFixtures.close(have?.volumeKg, want.volumeKg), "\(c.name) \(id)")
            }
        }
    }
}
