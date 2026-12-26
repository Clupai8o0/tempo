import Foundation

// Match the phone's three decimal places without carrying binary rounding into the saved JSON.
private func weight(_ number: Double) throws -> Decimal {
    guard number.isFinite, var input = Decimal(string: String(number)) else {
        throw StoreError.weightOutOfRange
    }
    var result = Decimal()
    NSDecimalRound(&result, &input, 3, .plain)
    return result
}

private func number(_ decimal: Decimal) -> Double {
    NSDecimalNumber(decimal: decimal).doubleValue
}

extension SyncMove {
    init(_ row: CustomMoveRow) throws {
        // A move from an old Android backup can have none of these.
        let name = row.name.isEmpty ? "Own move" : row.name
        let muscle = SyncLimits.muscles.contains(row.muscle) ? row.muscle : "Core"
        let equipment = SyncLimits.equipment.contains(row.equipment) ? row.equipment : "Other"
        self.init(
            id: row.id, deleted: row.deletedAt != nil, name: name, muscle: muscle,
            equipment: equipment, baseKg: try weight(row.baseKg), reps: row.reps,
            hold: row.hold, assisted: row.assisted, seated: row.seated, cues: row.cues
        )
    }

    var record: CustomMoveRow {
        let move = Move(
            slug: "custom-\(id)", name: name, muscle: muscle, equipment: equipment, hold: hold,
            reps: reps, baseKg: number(baseKg), assisted: assisted, cues: cues, seated: seated
        )
        return CustomMoveRow(id: id, slug: move.slug, move: move)
    }
}

extension SyncSession {
    init(_ row: SessionRecord) throws {
        guard let end = row.endedAt else {
            throw StoreError.corrupt("open session")
        }
        self.init(
            id: row.id, deleted: row.deletedAt != nil, startedAt: row.startedAt, endedAt: end,
            timeZone: row.timeZone, localDay: row.localDay, localHour: row.localHour, title: row.planName,
            quiet: row.quiet, feel: row.feel, source: row.source, legacySets: row.legacySets,
            legacyVolumeKg: try row.legacyVolumeKg.map(weight), notes: row.notes
        )
    }

    func record(previous: SessionRecord?, zone: TimeZone) -> SessionRecord {
        let start = Date(timeIntervalSince1970: Double(startedAt) / 1000)
        // Travel must not move an earlier chat workout when only its notes changed.
        let prior = previous?.startedAt == startedAt ? previous : nil
        // Foundation reads "UTC" back as "GMT", so the name is kept as it came.
        let name = [timeZone, prior?.timeZone].compactMap(\.self).first { TimeZone(identifier: $0) != nil } ?? zone.identifier
        let localZone = TimeZone(identifier: name) ?? zone
        return SessionRecord(
            id: id, startedAt: startedAt, endedAt: endedAt, timeZone: name,
            localDay: localDay ?? LocalDay(start, in: localZone).description,
            localHour: localHour ?? Store.localHour(start, in: localZone), planId: previous?.planId,
            planName: title, quiet: quiet, feel: feel, source: source,
            legacySets: legacySets, legacyVolumeKg: legacyVolumeKg.map(number), notes: notes
        )
    }
}

extension SyncSet {
    init(_ row: SetRecord) throws {
        self.init(
            id: row.id, deleted: row.deletedAt != nil, exercise: row.exercise, block: row.block, seq: row.seq,
            doneAt: row.doneAt, localDay: row.localDay, weightKg: try weight(row.weightKg), reps: row.reps,
            holdSeconds: row.holdSeconds, rpe: row.rpe, enteredWeight: try row.enteredWeight.map(weight),
            enteredUnit: row.enteredUnit, notes: row.notes
        )
    }

    func record(session: String, zone: TimeZone) -> SetRecord {
        let done = Date(timeIntervalSince1970: Double(doneAt) / 1000)
        return SetRecord(
            id: id, sessionId: session, exercise: exercise, block: block, seq: seq,
            doneAt: doneAt, localDay: localDay ?? LocalDay(done, in: zone).description,
            weightKg: number(weightKg), reps: holdSeconds == nil ? reps : nil,
            holdSeconds: holdSeconds, rpe: storedRpe(rpe), enteredWeight: enteredWeight.map(number),
            enteredUnit: enteredUnit, notes: notes
        )
    }
}
