import Foundation

/// One move and how many sets of it.
public struct PickItem: Sendable, Hashable, Codable {
    public var slug: String
    public var sets: Int

    public init(slug: String, sets: Int) {
        self.slug = slug
        self.sets = sets
    }
}

/// What happened to one planned move when something hurts.
public struct HurtChange: Sendable, Hashable, Codable {
    public enum Kind: String, Sendable, Codable {
        case kept, swap, removed
    }

    public var from: String
    public var to: String?
    public var kind: Kind

    public init(from: String, to: String?, kind: Kind) {
        self.from = from
        self.to = to
        self.kind = kind
    }
}

/// The adjusted plan and what changed to make it.
public struct HurtResult: Sendable, Hashable, Codable {
    public var items: [PickItem]
    public var changes: [HurtChange]

    public init(items: [PickItem], changes: [HurtChange]) {
        self.items = items
        self.changes = changes
    }
}

/// Selection rules, ported from `packages/catalog/tools/selection.py`. Every rank ends in the slug,
/// so answers do not depend on the order of the catalogue.
public enum Picks {
    /// A first plan of up to four moves for a goal (stronger, well, skill, back) and kit.
    public static func starterPlan(goal: String, kit: [String], in catalog: Catalogue) -> (name: String, items: [PickItem]) {
        let goal = equipmentPreference[goal] == nil ? "back" : goal
        let preference = equipmentPreference[goal] ?? []
        let pool = catalog.moves.filter { $0.kind == "strength" && $0.level != "expert" && $0.fits(kit: kit) }
        var picked: Set<String> = []
        var items: [PickItem] = []

        func take(_ move: Move) {
            picked.insert(move.slug)
            items.append(PickItem(slug: move.slug, sets: 3))
        }

        func best(_ candidates: [Move], slotMuscle: String?) -> Move? {
            func rank(_ move: Move) -> (Int, Int, Int, Int, String) {
                (
                    move.staple ? 0 : 1,
                    slotMuscle != nil && move.muscle != slotMuscle ? 1 : 0,
                    preference.firstIndex(of: move.equipment) ?? preference.count,
                    levelRank(move.level),
                    move.slug
                )
            }
            return candidates.min { a, b in
                let x = rank(a)
                let y = rank(b)
                if (x.0, x.1, x.2) != (y.0, y.1, y.2) {
                    return (x.0, x.1, x.2) < (y.0, y.1, y.2)
                }
                return (x.3, x.4) < (y.3, y.4)
            }
        }

        for slot in starterSlots(goal: goal, kit: kit) {
            // A hold only stands in for the core slot, and the sibling pattern inherits that.
            let allowHold = slot == "core"
            for pattern in [slot, siblingPatterns[slot]].compactMap({ $0 }) {
                let candidates = pool.filter {
                    $0.pattern == pattern && !picked.contains($0.slug) && (allowHold || !$0.hold)
                }
                if let move = best(candidates, slotMuscle: slotMuscles[pattern]) {
                    take(move)
                    break
                }
            }
        }

        while items.count < 4 {
            guard let move = best(pool.filter { !picked.contains($0.slug) }, slotMuscle: nil) else {
                break
            }
            take(move)
        }

        return (goal == "back" ? "Full body, easy" : "Full body", Array(items.prefix(4)))
    }

    /// The closest stand-ins for a move, best first; `area` rules out moves that load a sore joint.
    public static func swaps(
        for slug: String, kit: [String], exclude: [String] = [], area: String? = nil, limit: Int = 8,
        in catalog: Catalogue
    ) -> [String] {
        guard let target = catalog[slug] else {
            return []
        }
        let excluded = Set(exclude)
        let sore = area.flatMap { $0.isEmpty ? nil : $0 }
        let targetLevel = levelRank(target.level)
        var ranked: [(bucket: Int, staple: Int, level: Int, equipment: Int, slug: String)] = []
        for move in catalog.moves {
            if move.slug == slug || excluded.contains(move.slug) || move.kind != target.kind || !move.fits(kit: kit) {
                continue
            }
            if let sore, move.loads.contains(sore) {
                continue
            }
            // With a sore joint, a near muscle is too far a stand-in.
            guard let bucket = swapBucket(target: target, candidate: move), sore == nil || bucket <= 3 else {
                continue
            }
            ranked.append((
                bucket,
                move.staple ? 0 : 1,
                abs(levelRank(move.level) - targetLevel),
                move.equipment == target.equipment ? 0 : 1,
                move.slug
            ))
        }
        ranked.sort { a, b in
            if (a.bucket, a.staple, a.level) != (b.bucket, b.staple, b.level) {
                return (a.bucket, a.staple, a.level) < (b.bucket, b.staple, b.level)
            }
            return (a.equipment, a.slug) < (b.equipment, b.slug)
        }
        return ranked.prefix(max(0, limit)).map(\.slug)
    }

    /// Replaces or drops the moves that load a sore area, keeping the plan from ending up empty.
    public static func hurt(items: [PickItem], area: String, kit: [String], in catalog: Catalogue) -> HurtResult {
        var out: [PickItem] = []
        var changes: [HurtChange] = []
        var used = items.map(\.slug)

        for item in items {
            guard let move = catalog[item.slug] else {
                changes.append(HurtChange(from: item.slug, to: nil, kind: .removed))
                continue
            }
            if !move.loads.contains(area) {
                out.append(item)
                changes.append(HurtChange(from: item.slug, to: item.slug, kind: .kept))
                continue
            }
            if let slug = swaps(for: item.slug, kit: kit, exclude: used, area: area, limit: 1, in: catalog).first {
                used.append(slug)
                out.append(PickItem(slug: slug, sets: item.sets))
                changes.append(HurtChange(from: item.slug, to: slug, kind: .swap))
            } else {
                changes.append(HurtChange(from: item.slug, to: nil, kind: .removed))
            }
        }

        if out.isEmpty {
            let core = catalog.moves.filter {
                $0.staple && $0.pattern == "core" && !$0.loads.contains(area) && $0.fits(kit: kit)
            }
            let fallback = core.min { a, b in
                if a.hold != b.hold {
                    return a.hold
                }
                return a.slug < b.slug
            }
            if let fallback {
                out.append(PickItem(slug: fallback.slug, sets: 3))
            }
        }

        return HurtResult(items: out, changes: changes)
    }

    private static let equipmentPreference: [String: [String]] = [
        "stronger": ["Barbell", "Dumbbell", "Machine", "Cable", "Kettlebell", "Bodyweight", "Bands", "Other"],
        "well": ["Kettlebell", "Bodyweight", "Dumbbell", "Cable", "Bands", "Machine", "Barbell", "Other"],
        "skill": ["Bodyweight", "Kettlebell", "Dumbbell", "Barbell", "Bands", "Cable", "Machine", "Other"],
        "back": ["Bodyweight", "Dumbbell", "Kettlebell", "Bands", "Cable", "Machine", "Barbell", "Other"],
    ]

    private static let siblingPatterns: [String: String] = [
        "squat": "lunge", "lunge": "squat",
        "hinge": "bridge", "bridge": "hinge",
        "push_h": "push_v", "push_v": "push_h",
        "pull_h": "pull_v", "pull_v": "pull_h",
        "curl": "extend", "extend": "curl",
    ]

    private static let nearMuscles: [String: Set<String>] = [
        "Legs": ["Glutes"],
        "Glutes": ["Legs"],
        "Back": ["Arms"],
        "Chest": ["Shoulders", "Arms"],
        "Shoulders": ["Chest"],
        "Arms": ["Back", "Chest"],
        "Core": ["Glutes"],
    ]

    // No entry for hinge: any muscle will do.
    private static let slotMuscles: [String: String] = [
        "squat": "Legs", "lunge": "Legs", "bridge": "Glutes", "push_h": "Chest", "push_v": "Shoulders",
        "pull_h": "Back", "pull_v": "Back", "core": "Core", "curl": "Arms", "extend": "Arms",
    ]

    private static func levelRank(_ level: String) -> Int {
        switch level {
        case "intermediate":
            return 1
        case "expert":
            return 2
        default:
            return 0
        }
    }

    private static func starterSlots(goal: String, kit: [String]) -> [String] {
        if kit.contains("Seated setup") {
            return ["push_v", "pull_h", "curl", "push_h"]
        }
        switch goal {
        case "stronger":
            return ["squat", "push_h", "hinge", "pull_h"]
        case "well":
            return ["core", "hinge", "push_h", "pull_h"]
        case "skill":
            return ["pull_v", "hinge", "push_v", "push_h"]
        default:
            return ["push_h", "core", "hinge", "push_v"]
        }
    }

    // Hinges and bridges train the back of the body as one: a deadlift (Back) matches an RDL (Legs).
    private static func muscleGroup(_ move: Move) -> String {
        if (move.pattern == "hinge" || move.pattern == "bridge") && ["Legs", "Back", "Glutes"].contains(move.muscle) {
            return "Posterior"
        }
        return move.muscle
    }

    /// 0 same pattern and muscle, 1 same pattern, 2 sibling pattern, 3 same muscle, 4 near.
    private static func swapBucket(target: Move, candidate: Move) -> Int? {
        let samePattern = candidate.pattern == target.pattern
        let sameMuscle = muscleGroup(target) == muscleGroup(candidate)
        if samePattern {
            return sameMuscle ? 0 : 1
        }
        if candidate.pattern == "other" || candidate.pattern == "stretch" {
            return nil
        }
        if candidate.hold && !target.hold {
            return nil
        }
        if siblingPatterns[target.pattern] == candidate.pattern {
            return 2
        }
        if sameMuscle {
            return 3
        }
        if nearMuscles[target.muscle]?.contains(candidate.muscle) == true {
            return 4
        }
        return nil
    }
}
