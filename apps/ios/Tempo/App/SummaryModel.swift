import Foundation
import Observation
import TempoCore

/// The finished session, how it felt, and what that changes for next time.
@MainActor
@Observable
final class SummaryModel {
    let summary: SessionSummary
    let earned: [Milestone]
    let medals: [MedalGain]
    /// The first session ever.
    let isFirst: Bool
    /// Days since the session before, when that was two weeks or more.
    let gap: Int?
    private(set) var feel: String?
    private(set) var next: [NextTime]

    @ObservationIgnored private let open: OpenWorkout
    @ObservationIgnored private let facts: [String: MoveFacts]
    @ObservationIgnored private unowned let app: AppModel

    init(_ summary: SessionSummary, open: OpenWorkout, facts: [String: MoveFacts], earned: [Milestone], medals: [MedalGain], before: LocalDay?, app: AppModel) {
        self.summary = summary
        self.open = open
        self.facts = facts
        self.earned = earned
        self.medals = medals
        self.app = app
        isFirst = before == nil
        gap = before.map { LocalDay(summary.startedAt, in: .current) - $0 }.flatMap { $0 >= 14 ? $0 : nil }
        next = open.nextTime(feel: nil, facts: facts)
    }

    func pick(_ feel: String) {
        let value = self.feel == feel ? nil : feel
        self.feel = value
        next = open.nextTime(feel: value, facts: facts)
        let id = summary.sessionId
        app.change { try await $0.setFeel(session: id, feel: value, now: Date()) }
    }
}
