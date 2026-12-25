import Testing
@testable import TempoCore

@Suite("Medals rules")
struct MedalsTests {
    private static func day(_ text: String) -> LocalDay {
        LocalDay(text)!
    }

    private static func track(_ kind: MedalTrack, in all: [MedalProgress]) -> MedalProgress? {
        all.first { $0.track == kind }
    }

    @Test("Every ladder rises strictly in both units with equal length")
    func ladders() {
        for kind in MedalTrack.allCases {
            let kg = kind.steps(.kg)
            let lb = kind.steps(.lb)
            #expect(!kg.isEmpty, "\(kind.rawValue) has steps")
            #expect(kg.count == lb.count, "\(kind.rawValue) has equal lengths")
            for pair in zip(kg, kg.dropFirst()) {
                #expect(pair.0 < pair.1, "\(kind.rawValue) kg rises strictly")
            }
            for pair in zip(lb, lb.dropFirst()) {
                #expect(pair.0 < pair.1, "\(kind.rawValue) lb rises strictly")
            }
        }
    }

    @Test("Every medal exercise slug exists in the bundled catalogue")
    func slugsInCatalogue() throws {
        let catalogue = try Catalogue.bundled()
        for kind in MedalTrack.allCases {
            for slug in kind.exercises {
                #expect(catalogue[slug] != nil, "missing \(slug) for \(kind.rawValue)")
            }
        }
        #expect(MedalTrack.total.exercises.isEmpty)
        #expect(MedalTrack.bests.exercises.isEmpty)
        #expect(MedalTrack.checkIns.exercises.isEmpty)
    }

    @Test("Track order matches allCases and check-ins is omitted when disabled")
    func orderAndOmission() {
        let withCheckIns = Medals.progress(lifts: [], sessions: [], weighInDays: [], unit: .kg, countsCheckIns: true)
        #expect(withCheckIns.map(\.track) == MedalTrack.allCases)
        #expect(withCheckIns.allSatisfy { $0.value == 0 && $0.days.isEmpty })

        let withoutCheckIns = Medals.progress(lifts: [], sessions: [], weighInDays: [], unit: .kg, countsCheckIns: false)
        #expect(withoutCheckIns.map(\.track) == MedalTrack.allCases.filter { $0 != .checkIns })
    }

    @Test("Lift steps: exact hit, just under, several steps in one lift, and variant slugs")
    func liftSteps() throws {
        let d1 = Self.day("2026-01-05")
        let d2 = Self.day("2026-01-12")
        let d3 = Self.day("2026-01-19")
        let d4 = Self.day("2026-01-26")
        let lifts = [
            MedalLift(day: d1, exercise: "barbell-squat", kg: 39.75),
            MedalLift(day: d2, exercise: "front-barbell-squat", kg: 40),
            MedalLift(day: d3, exercise: "barbell-full-squat", kg: 100),
            MedalLift(day: d4, exercise: "barbell-squat", kg: 80),
        ]
        let squat = try #require(Self.track(.squat, in: Medals.progress(
            lifts: lifts, sessions: [], weighInDays: [], unit: .kg, countsCheckIns: false
        )))
        #expect(squat.value == 100)
        #expect(squat.days == [d2, d3, d3, d3])
        #expect(squat.latest == 100)
        #expect(squat.next == 120)
    }

    @Test("135 lb typed through EnteredWeight earns the 135 lb step, and just under does not")
    func enteredPounds() throws {
        let d1 = Self.day("2026-02-01")
        let d2 = Self.day("2026-02-08")
        let under = EnteredWeight(value: 134.75, unit: .lb).kg
        let exact = EnteredWeight(value: 135, unit: .lb).kg

        let first = try #require(Self.track(.bench, in: Medals.progress(
            lifts: [MedalLift(day: d1, exercise: "barbell-bench-press-medium-grip", kg: under)],
            sessions: [], weighInDays: [], unit: .lb, countsCheckIns: false
        )))
        #expect(first.value == 134.75)
        #expect(first.days == [d1, d1])
        #expect(first.latest == 95)
        #expect(first.next == 135)

        let second = try #require(Self.track(.bench, in: Medals.progress(
            lifts: [
                MedalLift(day: d1, exercise: "barbell-bench-press-medium-grip", kg: under),
                MedalLift(day: d2, exercise: "bench-press-powerlifting", kg: exact),
            ],
            sessions: [], weighInDays: [], unit: .lb, countsCheckIns: false
        )))
        #expect(second.value == 135)
        #expect(second.days == [d1, d1, d2])
        #expect(second.latest == 135)
    }

    @Test("Total volume crosses steps on the right session in kg and in lb")
    func totalVolume() throws {
        let d1 = Self.day("2026-01-01")
        let d2 = Self.day("2026-01-08")
        let d3 = Self.day("2026-01-15")
        let kgSessions = [
            MedalSession(day: d1, volumeKg: 6000, records: 0),
            MedalSession(day: d2, volumeKg: 4000, records: 0),
            MedalSession(day: d3, volumeKg: 15000, records: 0),
        ]
        let kgTotal = try #require(Self.track(.total, in: Medals.progress(
            lifts: [], sessions: kgSessions, weighInDays: [], unit: .kg, countsCheckIns: false
        )))
        #expect(kgTotal.value == 25_000)
        #expect(kgTotal.days == [d2, d3])

        // 25,000 lb is 11,339.80925 kg; split across three sessions to exercise floating point dust.
        let oneThird = 25_000 * 0.45359237 / 3
        let lbSessions = [
            MedalSession(day: d1, volumeKg: oneThird, records: 0),
            MedalSession(day: d2, volumeKg: oneThird, records: 0),
            MedalSession(day: d3, volumeKg: oneThird, records: 0),
        ]
        let lbTotal = try #require(Self.track(.total, in: Medals.progress(
            lifts: [], sessions: lbSessions, weighInDays: [], unit: .lb, countsCheckIns: false
        )))
        #expect(lbTotal.days == [d3])
        #expect(lbTotal.latest == 25_000)
        #expect(lbTotal.next == 50_000)
    }

    @Test("Bests accumulates records across sessions")
    func bests() throws {
        let d1 = Self.day("2026-01-02")
        let d2 = Self.day("2026-01-05")
        let d3 = Self.day("2026-01-09")
        let sessions = [
            MedalSession(day: d1, volumeKg: 1000, records: 3),
            MedalSession(day: d2, volumeKg: 1000, records: 2),
            MedalSession(day: d3, volumeKg: 1000, records: 6),
        ]
        let bests = try #require(Self.track(.bests, in: Medals.progress(
            lifts: [], sessions: sessions, weighInDays: [], unit: .kg, countsCheckIns: false
        )))
        #expect(bests.value == 11)
        #expect(bests.days == [d2, d3])
        #expect(bests.latest == 10)
        #expect(bests.next == 25)
    }

    @Test("Check-ins counts distinct Monday-start weeks across month ends and ignores duplicates in a week")
    func checkInsWeeks() throws {
        // 2026-03-30 is a Monday; 2026-04-01 is Wednesday of the same week.
        let days = [
            Self.day("2026-03-09"), // week 1
            Self.day("2026-03-11"), // still week 1
            Self.day("2026-03-16"), // week 2
            Self.day("2026-03-23"), // week 3
            Self.day("2026-03-28"), // still week 3
            Self.day("2026-03-30"), // week 4 (first weigh-in of the week crossing month end)
            Self.day("2026-04-01"), // still week 4 in April
        ]
        let checkIns = try #require(Self.track(.checkIns, in: Medals.progress(
            lifts: [], sessions: [], weighInDays: days, unit: .kg, countsCheckIns: true
        )))
        #expect(checkIns.value == 4)
        #expect(checkIns.days == [Self.day("2026-03-30")])
        #expect(checkIns.latest == 4)
        #expect(checkIns.next == 12)
    }

    @Test("Share reports progress at zero, in the middle, right on a step, and when all are earned")
    func share() {
        let steps = MedalTrack.press.steps(.kg)
        let d = Self.day("2026-03-01")

        let zero = MedalProgress(track: .press, value: 0, steps: steps, days: [])
        #expect(zero.share == 0)

        let halfFirst = MedalProgress(track: .press, value: 10, steps: steps, days: [])
        #expect(halfFirst.share == 0.5)

        let onStep = MedalProgress(track: .press, value: 20, steps: steps, days: [d])
        #expect(onStep.share == 0)

        let middle = MedalProgress(track: .press, value: 25, steps: steps, days: [d])
        #expect(middle.share == 0.5)

        let all = MedalProgress(track: .press, value: 120, steps: steps, days: Array(repeating: d, count: steps.count))
        #expect(all.next == nil)
        #expect(all.latest == 100)
        #expect(all.share == 1)
    }

    @Test("countsCheckIns respects missing profile, clinician target, noAutoTarget, just track, age under 19 and BMI")
    func countsCheckInsRule() {
        let today = Self.day("2026-03-10")
        let adult = BodyProfile(sex: .average, birthYear: 1995, heightCm: 180, weightKg: 75, activity: 2)

        #expect(Medals.countsCheckIns(body: nil, latestKg: nil, clinicianTarget: false, today: today))
        #expect(!Medals.countsCheckIns(body: nil, latestKg: nil, clinicianTarget: true, today: today))
        #expect(Medals.countsCheckIns(body: adult, latestKg: nil, clinicianTarget: false, today: today))
        #expect(!Medals.countsCheckIns(body: adult, latestKg: nil, clinicianTarget: true, today: today))

        var screened = adult
        screened.noAutoTarget = true
        #expect(!Medals.countsCheckIns(body: screened, latestKg: nil, clinicianTarget: false, today: today))

        var tracking = adult
        tracking.goal = .track
        #expect(!Medals.countsCheckIns(body: tracking, latestKg: nil, clinicianTarget: false, today: today))

        // Born 2007 in 2026: youngest possible age is 18, so excluded. Born 2006: youngest is 19, allowed.
        var teen = adult
        teen.birthYear = 2007
        #expect(!Medals.countsCheckIns(body: teen, latestKg: nil, clinicianTarget: false, today: today))
        teen.birthYear = 2006
        #expect(Medals.countsCheckIns(body: teen, latestKg: nil, clinicianTarget: false, today: today))

        // At 200 cm, 74 kg is BMI 18.5 exactly; 73.9 kg is under 18.5.
        let thin = BodyProfile(sex: .average, birthYear: 1995, heightCm: 200, weightKg: 73.9, activity: 2)
        #expect(!Medals.countsCheckIns(body: thin, latestKg: nil, clinicianTarget: false, today: today))
        #expect(Medals.countsCheckIns(body: thin, latestKg: 74, clinicianTarget: false, today: today))

        let healthy = BodyProfile(sex: .average, birthYear: 1995, heightCm: 200, weightKg: 80, activity: 2)
        #expect(!Medals.countsCheckIns(body: healthy, latestKg: 73.9, clinicianTarget: false, today: today))
    }
}
