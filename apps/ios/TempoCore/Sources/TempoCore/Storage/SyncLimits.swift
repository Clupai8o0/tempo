import Foundation

/// What the server takes. One row outside this would refuse the whole batch, so such a row waits on the phone
/// until it is edited. `apps/api/app/schemas/sync.py` holds the same numbers.
enum SyncLimits {
    static let muscles: Set = ["Arms", "Back", "Chest", "Core", "Glutes", "Legs", "Shoulders"]
    static let equipment: Set = [
        "Bands", "Barbell", "Bodyweight", "Cable", "Dumbbell", "Kettlebell", "Machine", "Other"
    ]

    static func fit(_ move: SyncMove) -> Bool {
        !move.name.isEmpty && word(move.name) && muscles.contains(move.muscle) && equipment.contains(move.equipment)
            && weight(move.baseKg) && count(move.reps) && move.cues.count <= 1000 && move.cues.allSatisfy(note)
    }

    static func fit(_ session: SyncSession) -> Bool {
        time(session.startedAt) && time(session.endedAt) && session.startedAt <= session.endedAt
            && word(session.timeZone) && word(session.title) && word(session.feel) && note(session.notes)
            && count(session.legacySets) && weight(session.legacyVolumeKg)
            && session.localHour.map((0...23).contains) ?? true
    }

    static func fit(_ set: SyncSet) -> Bool {
        word(set.exercise) && count(set.block) && count(set.seq) && time(set.doneAt) && weight(set.weightKg)
            && count(set.reps) && count(set.holdSeconds) && set.rpe.map((1...10).contains) ?? true
            && weight(set.enteredWeight) && note(set.notes)
    }

    private static func word(_ text: String?) -> Bool {
        fits(text, 5000)
    }

    private static func note(_ text: String?) -> Bool {
        fits(text, 100_000)
    }

    // The server counts code points and Postgres cannot store a zero byte.
    private static func fits(_ text: String?, _ most: Int) -> Bool {
        guard let text else {
            return true
        }
        return text.unicodeScalars.count <= most && !text.unicodeScalars.contains("\0")
    }

    private static func count(_ number: Int?) -> Bool {
        number.map((0...2_147_483_647).contains) ?? true
    }

    private static func weight(_ kg: Decimal?) -> Bool {
        kg.map((0...1_000_000_000).contains) ?? true
    }

    /// 1900 to 2100.
    private static func time(_ milliseconds: Int64) -> Bool {
        (-2_208_988_800_000...4_102_444_800_000).contains(milliseconds)
    }
}
