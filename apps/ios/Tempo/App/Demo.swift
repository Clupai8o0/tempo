#if DEBUG
import Foundation
import TempoCore
import UIKit

/// Made-up people for screenshots and tests, kept in memory only.
/// `-demo fresh|maya|big`, then optionally `-tab progress`, `-route week`, `-sheet logMeal`.
/// `-people 3` puts more people on the phone, and `-account YES` signs Maya in.
/// With `-server http://localhost:8000` they sign in to that server for real, instead of to a made-up one.
enum Demo {
    static var name: String? {
        UserDefaults.standard.string(forKey: "demo")
    }

    static var fakesServer: Bool {
        name != nil && UserDefaults.standard.string(forKey: "server") == nil
    }

    private static let others = [("Sam", "avatar_man", "grove"), ("Priya", "avatar_woman", "aurora"), ("Alex", "avatar_nb", "dawn"), ("Joan", "avatar_older", "chalk")]

    /// Maya, and as many others as `-people` asks for.
    static func people() -> ProfileList {
        let settings = UserDefaults.standard
        let now = Date()
        var list = ProfileList(first: DeviceProfile(
            id: ProfileList.firstId, name: name == "new" ? "" : "Maya", avatar: "avatar_woman", theme: Palette.named(settings.string(forKey: "demo-theme")).id,
            lastUsed: now, account: isSignedIn(ProfileList.firstId) ? DemoServer.account : nil
        ))
        for (index, other) in others.prefix(max(0, settings.integer(forKey: "people") - 1)).enumerated() {
            list.add(DeviceProfile(
                id: "demo-\(index)", name: other.0, avatar: other.1, theme: Palette.named(other.2).id, lastUsed: now.addingTimeInterval(Double(index + 1) * -86_400),
                account: index == 0 ? Account(id: "sam", email: "sam@example.com", name: "Sam") : nil, needsSignIn: index == 0
            ))
        }
        return list
    }

    static func isSignedIn(_ id: DeviceProfile.ID) -> Bool {
        id == ProfileList.firstId && UserDefaults.standard.bool(forKey: "account")
    }

    static func open(_ demo: String, for profile: DeviceProfile, catalogue: Catalogue) async throws -> Store {
        let store = Store(database: try AppDatabase.inMemory(), catalogue: catalogue)
        // Someone who was only just added has the welcome before them.
        let isMaya = profile.id == ProfileList.firstId
        let name = isMaya ? demo : profile.id.hasPrefix("demo-") ? "maya" : "new"
        let now = Date()
        let zone = TimeZone.current
        let today = LocalDay(now, in: zone)
        guard name != "new" else {
            return store
        }
        try await store.createPerson(
            Person(
                id: store.newId(now: now), displayName: profile.name, pronouns: isMaya ? "She/her" : nil, avatar: profile.avatar ?? "initials", trainGoal: "stronger",
                kit: ["Full gym"], unit: WeightUnit(rawValue: UserDefaults.standard.string(forKey: "demo-unit") ?? "kg") ?? .kg, theme: profile.theme
            ),
            now: now
        )
        try await store.setWeekGoal(3, now: now, zone: zone)
        if name == "maya" || name == "big" {
            try await history(store, sessions: name == "big" ? 800 : 46, today: today, now: now, zone: zone)
            try await plans(store, now: now)
            try await food(store, today: today, now: now, zone: zone)
        }
        return store
    }

    private static let days: [(name: String, moves: [(slug: String, kg: Double, reps: Int, step: Double)])] = [
        ("Upper A", [
            ("barbell-bench-press-medium-grip", 70, 5, 0.9), ("pullups", 0, 6, 0), ("dumbbell-shoulder-press", 16, 8, 0.2),
            ("seated-cable-rows", 45, 10, 0.6), ("triceps-pushdown", 20, 12, 0.3),
        ]),
        ("Lower A", [
            ("barbell-full-squat", 85, 5, 1.2), ("romanian-deadlift", 70, 8, 0.8), ("standing-calf-raises", 60, 12, 0.5), ("plank", 0, 45, 0),
        ]),
        ("Upper B", [
            ("incline-dumbbell-press", 22, 8, 0.25), ("seated-cable-rows", 47.5, 10, 0.6), ("dumbbell-shoulder-press", 17, 8, 0.2),
            ("dumbbell-bicep-curl", 10, 12, 0.1),
        ]),
    ]

    private static func history(_ store: Store, sessions count: Int, today: LocalDay, now: Date, zone: TimeZone) async throws {
        var rows: [[String: Any]] = []
        for index in 0..<count {
            let back = count - index
            let week = (back - 1) / 3
            let day = today + -(week * 7 + [2, 4, 6][(back - 1) % 3])
            // A missed week in the middle, as real people have.
            if week == 7 && count < 100 {
                continue
            }
            let plan = days[index % 3]
            var lifts: [String: [[String: Any]]] = [:]
            var sets = 0
            var volume = 0.0
            for move in plan.moves {
                let kg = move.kg == 0 ? 0 : ((move.kg + move.step * Double(min(index, 46) / 3)) / 2.5).rounded() * 2.5
                lifts[move.slug] = (0..<3).map { set in
                    let reps = max(1, move.reps - (set == 2 && index % 2 == 0 ? 1 : 0))
                    sets += 1
                    volume += kg * Double(reps)
                    return ["w": kg, "r": reps, "rpe": 7 + Double(set) * 0.5]
                }
            }
            rows.append([
                "date": day.description, "ex": plan.moves.map(\.slug), "sets": sets, "volume": volume, "hour": 18, "goal": 3,
                "mins": 41 + index % 13, "feel": ["Good", "Hard", "Good", "Easy"][index % 4], "lifts": lifts,
            ])
        }
        let file: [String: Any] = ["id": "demo", "history": rows]
        try await store.importAndroid(JSONSerialization.data(withJSONObject: file), now: now, zone: zone)
    }

    private static func plans(_ store: Store, now: Date) async throws {
        let weekday = LocalDay(now, in: .current).weekday
        for (index, day) in days.enumerated() {
            let plan = Plan(id: store.newId(now: now), name: day.name, items: day.moves.map {
                PlanLine(id: store.newId(now: now), exercise: $0.slug, sets: 3)
            })
            try await store.savePlan(plan, now: now)
            try await store.setWeekSlot(weekday: (weekday - 1 + index * 2) % 7 + 1, planId: plan.id, now: now)
        }
    }

    private static func food(_ store: Store, today: LocalDay, now: Date, zone: TimeZone) async throws {
        try await store.saveBody(BodyProfile(sex: .female, birthYear: 1994, heightCm: 168, weightKg: 66, activity: 2, goal: .lose, pace: .gentle), now: now)
        try await store.setTarget(kcal: 1950, byClinician: false, now: now, zone: zone)
        let meals: [(String, Int)] = [("Porridge and berries", 380), ("Chicken wrap", 560), ("Pasta with pesto", 720), ("Greek yoghurt", 180)]
        for back in stride(from: 20, through: 1, by: -1) where back != 9 {
            for (index, meal) in meals.enumerated() where index < 3 || back % 2 == 0 {
                let seconds: Double = Double(index * 60 - back * 86_400)
                let kcal: Int = meal.1 + (back * 37 + index * 53) % 160
                try await store.addMeal(
                    title: meal.0, breakdown: .typed(kcal), source: .typed, occurredAt: now.addingTimeInterval(seconds), now: now, zone: zone
                )
            }
        }
        for (index, meal) in meals.prefix(2).enumerated() {
            try await store.addMeal(
                title: meal.0, breakdown: .typed(meal.1), source: .typed,
                occurredAt: now.addingTimeInterval(Double(index - 2) * 60), now: now, zone: zone
            )
        }
        for back in stride(from: 54, through: 0, by: -3) {
            let kg: Double = 66 + Double(back) * 0.03 + Double(back % 4) * 0.2
            let at = now.addingTimeInterval(Double(back * -86_400 - 60))
            try await store.addWeighIn(value: EnteredWeight(body: kg, unit: .kg), at: at, now: now, zone: zone)
        }
    }

    /// Drawn stand-ins for progress pictures, in a folder that every launch starts again.
    @MainActor
    static func pictures(_ book: PictureBook, today: LocalDay) async {
        try? await book.deleteAll()
        guard name == "maya" || name == "big" else {
            return
        }
        let takes: [(back: Int, pose: PhotoPose, art: String, tone: Double)] = [
            (96, .front, "avatar_woman", 0.62), (54, .front, "avatar_woman", 0.7), (54, .side, "squat_woman", 0.7), (24, .front, "avatar_woman", 0.78),
            (3, .front, "avatar_woman", 0.86), (3, .side, "squat_woman", 0.86), (3, .back, "pullup_woman", 0.86),
        ]
        for (index, take) in takes.enumerated() {
            let size = CGSize(width: 900, height: 1200)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { context in
                UIColor(hue: 0.07, saturation: 0.28, brightness: take.tone, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                if let art = UIImage(named: "Art/\(take.art)")?.withTintColor(.black, renderingMode: .alwaysOriginal) {
                    let scale = min(780 / art.size.width, 1000 / art.size.height)
                    let drawn = CGSize(width: art.size.width * scale, height: art.size.height * scale)
                    art.draw(in: CGRect(x: (900 - drawn.width) / 2, y: 1200 - drawn.height, width: drawn.width, height: drawn.height))
                }
            }
            try? await book.keep(jpeg, as: ProgressPhoto(id: "demo-\(index)", day: today - take.back, pose: take.pose), era: book.era)
        }
    }
}

/// Tokens for a made-up person, gone when the app is.
final class DemoVault: TokenVault, @unchecked Sendable {
    private let lock = NSLock()
    private var tokens: AccountTokens?

    init(isSignedIn: Bool) {
        tokens = isSignedIn ? AccountTokens(access: "demo", refresh: "demo", expiresAt: .distantFuture) : nil
    }

    func load() -> AccountTokens? {
        lock.withLock { tokens }
    }

    func save(_ tokens: AccountTokens) {
        lock.withLock { self.tokens = tokens }
    }

    func clear() {
        lock.withLock { tokens = nil }
    }
}

/// Tempo's server as far as a demo needs it: everyone who signs in is Maya, and everything sent is taken.
/// `-demo-server offline` never answers.
struct DemoServer: ServerCalling {
    static let account = Account(id: "maya", email: "maya@example.com", name: "Maya")

    func send(_ request: URLRequest) async throws -> (status: Int, data: Data) {
        try await Task.sleep(for: .milliseconds(400))
        if UserDefaults.standard.string(forKey: "demo-server") == "offline" {
            throw AccountProblem.offline
        }
        switch request.url?.lastPathComponent {
        case "token":
            return (200, Data(#"{"access_token":"demo","refresh_token":"demo","expires_in":3600}"#.utf8))
        case "me" where request.httpMethod != "DELETE":
            return (200, try JSONEncoder().encode(Self.account))
        case "sync" where request.httpMethod == "POST":
            let sent = try JSONDecoder().decode(SyncPush.self, from: request.httpBody ?? Data())
            var results = sent.moves.map { SyncResult(kind: .move, id: $0.values.id, status: .ok, rev: 1) }
            for workout in sent.workouts {
                results += workout.session.map { [SyncResult(kind: .session, id: $0.values.id, status: .ok, rev: 1)] } ?? []
                results += workout.sets.map { SyncResult(kind: .set, id: $0.values.id, status: .ok, rev: 1) }
            }
            return (200, try JSONEncoder().encode(SyncPushResult(results: results)))
        case "sync":
            return (200, try JSONEncoder().encode(SyncPage(next: 0)))
        default:
            return (204, Data())
        }
    }
}

extension AppModel {
    /// Goes straight to the screen named in the launch arguments.
    func openDemoPlace() {
        let settings = UserDefaults.standard
        if let name = settings.string(forKey: "tab"), let tab = Tab.allCases.first(where: { String(describing: $0) == name }) {
            self.tab = tab
        }
        let routes: [String: Route] = [
            "week": .week, "newPlan": .newPlan(weekday: 2), "receipts": .receipts, "medals": .medals, "pictures": .pictures, "settings": .settings,
            "profile": .profile, "data": .data, "account": .account, "foodDay": .foodDay, "foodTarget": .foodTarget, "weights": .weights,
            "lift": .lift("barbell-bench-press-medium-grip"), "plan": .plan(app.plans.first?.id ?? ""),
        ]
        if let route = settings.string(forKey: "route").flatMap({ routes[$0] }) {
            open(route)
        }
        let sheets: [String: Sheet] = [
            "move": .move("barbell-bench-press-medium-grip", .library), "newMove": .newMove, "addMove": .addMove(), "weekGoal": .weekGoal,
            "hurt": .hurt, "rest": .rest, "logMeal": .logMeal(nil), "body": .body, "weighIn": .weighIn, "foodTarget": .foodTarget, "pickPlan": .pickPlan(weekday: 2),
            "milestone": .milestone(.first), "medal": .medal(.squat), "addPicture": .addPicture, "receipt": .receipt(today.weekStart + -7),
            "machine": .machine("seated-cable-rows"),
        ]
        if let sheet = settings.string(forKey: "sheet").flatMap({ sheets[$0] }) {
            self.sheet = sheet
        } else if settings.string(forKey: "sheet") == "session", let last = app.sessions.last {
            sheet = .session(last)
        } else if settings.string(forKey: "sheet") == "fixSet", let last = app.sessions.last {
            Task {
                sheet = try? await store?.session(id: last.id).first.map { .fixSet($0) }
            }
        } else if settings.string(forKey: "sheet") == "picture", let last = pictures.all.first(where: { $0.pose == .front }) {
            sheet = .picture(last)
        } else if settings.string(forKey: "sheet") == "meal", let last = app.food.meals.first {
            sheet = .meal(last)
        }
        switch settings.string(forKey: "train") {
        case "preview":
            train = .preview
        case "workout":
            train = .preview
            Task {
                await startWorkout(day.session.lines.map { FitLine(line: $0, sets: $0.sets, kept: true) })
            }
        default:
            break
        }
    }
}
#endif
