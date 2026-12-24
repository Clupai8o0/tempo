import Foundation
import Testing
@testable import TempoCore

/// 11 November 2026 is a Wednesday.
struct SessionPlanTests {
    static let catalogue = try! Catalogue.bundled()
    let today = LocalDay("2026-11-11")!
    let slugs = Array(Self.catalogue.moves.filter { !$0.hold && $0.baseKg > 0 }.prefix(6).map(\.slug))

    func plan(_ id: String, _ slugs: [String], sets: Int = 3) -> Plan {
        Plan(id: id, name: id.uppercased(), items: slugs.map { PlanLine(id: "\(id)-\($0)", exercise: $0, sets: sets, reps: 5, weightKg: 40) })
    }

    func app(plans: [Plan] = [], week: [Int: String] = [:], usual: String? = nil, day: DayFlag = DayFlag(), hurt: Hurt? = nil) -> Snapshot {
        let person = Person(id: "p", displayName: "Sam", trainGoal: "Get stronger", kit: ["Full gym"], theme: "tide", defaultPlanId: usual)
        return Snapshot(person: person, plans: plans, week: week, day: day, hurt: hurt, food: FoodSnapshot(day: today))
    }

    @Test func theWeekWinsOverTheUsualPlan() {
        let app = app(plans: [plan("a", [slugs[0]]), plan("b", [slugs[1]])], week: [3: "b"], usual: "a")
        let session = SessionPlan.today(today, in: app, catalogue: Self.catalogue)
        #expect(session.planId == "b")
        #expect(session.source == .week)
        #expect(!session.isRestDay)
    }

    @Test func aDayTheWeekLeavesOpenIsRest() {
        let app = app(plans: [plan("a", [slugs[0]]), plan("b", [slugs[1]])], week: [5: "b"], usual: "a")
        let session = SessionPlan.today(today, in: app, catalogue: Self.catalogue)
        #expect(session.isRestDay)
        #expect(session.planId == "a")
        let next = SessionPlan.next(after: today, in: app)
        #expect(next?.plan.id == "b")
        #expect(next?.day == LocalDay("2026-11-13"))
    }

    @Test func nextWrapsToTheSameWeekdayNextWeek() {
        let app = app(plans: [plan("a", [slugs[0]])], week: [3: "a"])
        #expect(SessionPlan.next(after: today, in: app)?.day == LocalDay("2026-11-18"))
        #expect(SessionPlan.next(after: today, in: self.app()) == nil)
    }

    @Test func emptyAndMissingPlansFallBackToTheStarter() {
        let app = app(plans: [plan("a", [])], week: [3: "a", 4: "gone"], usual: "gone")
        let session = SessionPlan.today(today, in: app, catalogue: Self.catalogue)
        #expect(session.source == .starter)
        #expect(!session.isRestDay)
        #expect(session.lines.count == 4)
    }

    @Test func extrasJoinOnceAndUnknownMovesLeave() {
        let day = DayFlag(extraMoves: [slugs[0], slugs[2], "not-a-move"])
        let app = app(plans: [plan("a", [slugs[0], "deleted-move"])], usual: "a", day: day)
        let session = SessionPlan.today(today, in: app, catalogue: Self.catalogue)
        #expect(session.lines.map(\.exercise) == [slugs[0], slugs[2]])
        #expect(session.lines[1].reps == nil)
    }

    @Test func anInjuryKeepsTheLinesItCanAndEndsOnItsLastDay() throws {
        let knee = try #require(Self.catalogue.moves.first { $0.loads.contains("Knee") && $0.kit.contains("Full gym") })
        let safe = try #require(Self.catalogue.moves.first { !$0.loads.contains("Knee") && $0.kit.contains("Full gym") && $0.muscle != knee.muscle })
        let plans = [plan("a", [knee.slug, safe.slug])]
        let hurt = Hurt(area: "Knee", untilDay: today)
        let session = SessionPlan.today(today, in: app(plans: plans, usual: "a", hurt: hurt), catalogue: Self.catalogue)
        #expect(session.changes.count == 2)
        #expect(!session.lines.contains { $0.exercise == knee.slug })
        #expect(session.lines.contains { $0.exercise == safe.slug && $0.reps == 5 && $0.weightKg == 40 })
        let after = SessionPlan.today(today + 1, in: app(plans: plans, usual: "a", hurt: hurt), catalogue: Self.catalogue)
        #expect(after.changes.isEmpty)
        #expect(after.lines.map(\.exercise) == [knee.slug, safe.slug])
    }

    @Test func fittingKeepsTwoMovesThenCutsThenDropsSets() {
        let session = SessionPlan(name: "A", source: .usual, lines: plan("a", Array(slugs.prefix(4)), sets: 4).items)
        #expect(session.minutes(in: Self.catalogue) == 56)
        #expect(session.fitting(minutes: 56, in: Self.catalogue).allSatisfy { $0.kept && $0.sets == 4 })
        let short = session.fitting(minutes: 25, in: Self.catalogue)
        #expect(short.map(\.kept) == [true, true, false, false])
        #expect(short.map(\.sets) == [4, 3, 4, 4])
        let tiny = session.fitting(minutes: 5, in: Self.catalogue)
        #expect(tiny.prefix(2).map(\.sets) == [2, 2])
    }

    @Test func aLaterShortMoveCanStillFit() {
        var lines = plan("a", Array(slugs.prefix(4)), sets: 3).items
        lines[2].sets = 6
        lines[3].sets = 1
        let rows = SessionPlan(name: "A", source: .usual, lines: lines).fitting(minutes: 28, in: Self.catalogue)
        #expect(rows.map(\.kept) == [true, true, false, true])
    }
}
