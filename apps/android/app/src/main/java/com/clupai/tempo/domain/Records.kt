package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.util.Locale

data class LiftRow(val date: String, val sets: List<LiftSet>, val h: Session)
data class LiftGain(val gain: Double, val month: String)
data class BiggestLiftGain(val gain: Double, val month: String, val id: String, val name: String)
data class WeightedDone(val id: String, val w: Double)
data class LastWeekStats(val label: String, val days: Int, val sets: Int, val volume: Double, val mins: Int, val goal: Int, val best: Session?, val w12: Int)

private fun recordNumber(n: Double): String = if (n == n.toLong().toDouble()) { n.toLong().toString() } else { n.toString() }
fun fmtDate(key: String, locale: Locale = Locale.getDefault()): String = formatDayMonth(key, locale, short = true)
fun liftHistory(p: Profile, id: String): List<LiftRow> = p.history.mapNotNull { h -> h.lifts?.get(id)?.takeIf { it.isNotEmpty() }?.let { LiftRow(h.date, it, h) } }.sortedBy { it.date }
fun lastLift(p: Profile, id: String): LiftRow? = liftHistory(p, id).lastOrNull()
fun topSet(sets: List<LiftSet>): LiftSet? = sets.maxWithOrNull(compareBy<LiftSet> { it.w }.thenBy { it.r })
fun fmtSets(id: String, sets: List<LiftSet>, catalog: Map<String, Exercise> = EX): String {
    val ex = catalog[id]
    if (ex?.hold == true) {
        return sets.joinToString(", ") { "${it.r} s" }
    }
    if (ex == null || ex.base <= 0) {
        return sets.joinToString(", ") { it.r.toString() } + " reps"
    }
    if (sets.isEmpty()) {
        return ""
    }
    if (sets.all { it.w == sets.first().w }) {
        return "${recordNumber(sets.first().w)} x ${sets.joinToString(", ") { it.r.toString() }}"
    }
    return sets.joinToString(", ") { "${recordNumber(it.w)} x ${it.r}" }
}
fun bestLiftRow(p: Profile, id: String): LiftRow? = liftHistory(p, id).filterNot { it.h.quiet }.fold<LiftRow, LiftRow?>(null) { best, row ->
    val t = topSet(row.sets)!!
    val b = best?.let { topSet(it.sets) }
    if (b == null || t.w > b.w || t.w == b.w && t.r > b.r) {
        row
    } else {
        best
    }
}
fun historyBestLine(p: Profile, id: String, catalog: Map<String, Exercise> = EX): String? {
    val ex = catalog[id] ?: return null
    val rows = liftHistory(p, id).filterNot { it.h.quiet }
    if (rows.isEmpty()) {
        return null
    }
    if (ex.hold || ex.base <= 0) {
        return "Best ${rows.flatMap { it.sets }.maxOf { it.r }} ${if (ex.hold) { "s" } else { "reps" }}"
    }
    val t = topSet(rows.flatMap { it.sets }) ?: return null
    return "Best ${recordNumber(t.w)} x ${t.r}"
}
fun liftRows12Weeks(p: Profile, id: String, today: LocalDate): List<LiftRow> {
    val start = today.minusDays((today.dayOfWeek.value - 1).toLong()).minusWeeks(11).toString()
    return liftHistory(p, id).filter { it.date >= start }
}
fun gain12Week(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX, locale: Locale = Locale.getDefault()): LiftGain? {
    if ((catalog[id]?.base ?: 0.0) <= 0) {
        return null
    }
    val rows = liftRows12Weeks(p, id, today).filterNot { it.h.quiet }
    if (rows.size < 2) {
        return null
    }
    val gain = fixedOne(topSet(rows.last().sets)!!.w - topSet(rows.first().sets)!!.w)
    if (gain <= 0) {
        return null
    }
    return LiftGain(gain, LocalDate.parse(rows.first().date).month.getDisplayName(java.time.format.TextStyle.FULL_STANDALONE, locale))
}
fun biggestGain12Week(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX): BiggestLiftGain? = catalog.values.mapNotNull { e -> gain12Week(p, e.id, today, catalog)?.let { BiggestLiftGain(it.gain, it.month, e.id, e.name) } }.maxByOrNull { it.gain }
fun bestLiftRowLine(p: Profile, id: String, catalog: Map<String, Exercise> = EX): String {
    val row = bestLiftRow(p, id) ?: return ""
    val ex = catalog[id] ?: return ""
    val t = topSet(row.sets) ?: return ""
    val value = if (ex.hold) { "${t.r} s" } else if (ex.base <= 0) { "${t.r} reps" } else { "${recordNumber(t.w)} x ${t.r}" }
    return "Best $value, ${fmtDate(row.date)}"
}
fun exercisesWithLifts(p: Profile, catalog: Map<String, Exercise> = EX): List<Exercise> {
    val known = catalog.values.filter { liftHistory(p, it.id).isNotEmpty() }
    return known.filter { it.base > 0 }.sortedByDescending { p.bests[it.id] ?: 0.0 } + known.filter { it.base <= 0 }.sortedWith(compareBy(java.text.Collator.getInstance()) { it.name })
}
fun setsPerMuscle30(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX): Map<String, Int> {
    val counts = listOf("Legs", "Back", "Chest", "Shoulders", "Glutes", "Core", "Arms").associateWith { 0 }.toMutableMap()
    for (h in p.history.filter { it.date >= today.minusDays(30).toString() }) {
        for ((id, sets) in h.lifts.orEmpty()) {
            val muscle = catalog[id]?.muscle
            if (muscle in counts) {
                counts[muscle!!] = counts.getValue(muscle) + sets.size
            }
        }
    }
    return counts
}
fun recomputeProfileTotals(p: Profile): Profile = p.copy(totalVolume = p.history.sumOf { it.volume }, totalSets = p.history.sumOf { it.sets })
fun recomputeSessionFromLifts(h: Session, catalog: Map<String, Exercise> = EX): Session = h.copy(volume = h.lifts.orEmpty().entries.sumOf { (id, sets) -> if ((catalog[id]?.base ?: 0.0) > 0) { sets.sumOf { it.w * it.r } } else { 0.0 } }, sets = h.lifts.orEmpty().values.sumOf { it.size })
fun recomputeBest(p: Profile, id: String, catalog: Map<String, Exercise> = EX): Profile {
    val ex = catalog[id] ?: return p
    if (ex.base <= 0) {
        return p
    }
    val best = liftHistory(p, id).filterNot { it.h.quiet }.flatMap { it.sets }.maxOfOrNull { it.w } ?: 0.0
    return p.copy(bests = p.bests + (id to if (best > 0) { best } else { ex.base }))
}
fun recheckLiftPrs(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX): Profile {
    val ex = catalog[id] ?: return p
    if (ex.base <= 0) {
        return p
    }
    var best = ex.base
    var total = p.totalPrs
    var td = p.today
    val history = p.history.toMutableList()
    for (index in history.indices.sortedBy { history[it].date }) {
        val h = history[index]
        val sets = h.lifts?.get(id)?.takeIf { it.isNotEmpty() } ?: continue
        if (h.prBy != null && !h.quiet) {
            var run = best
            var want = 0
            for (set in sets) {
                if (set.w > run) {
                    want++
                    run = set.w
                }
            }
            val delta = want - (h.prBy[id] ?: 0)
            if (delta != 0) {
                val by = h.prBy.toMutableMap()
                if (want > 0) {
                    by[id] = want
                } else {
                    by.remove(id)
                }
                history[index] = h.copy(prBy = by, prs = (h.prs + delta).coerceAtLeast(0))
                total = (total + delta).coerceAtLeast(0)
                if (h.date == today.toString()) {
                    val current = td?.takeIf { it.date == today.toString() } ?: Today(today.toString())
                    td = current.copy(prs = (current.prs + delta).coerceAtLeast(0))
                }
            }
        }
        if (!h.quiet) {
            best = maxOf(best, topSet(sets)!!.w)
        }
    }
    return p.copy(history = history, totalPrs = total, today = td)
}
fun sessionVolume(id: String, sets: List<LiftSet>, catalog: Map<String, Exercise> = EX): Double {
    val ex = catalog[id] ?: return 0.0
    return if (ex.base > 0) { sets.sumOf { it.w * it.r } } else { sets.sumOf { it.r }.toDouble() }
}
fun heaviestWeightedDone(w: Workout, catalog: Map<String, Exercise> = EX): WeightedDone? {
    var best: WeightedDone? = null
    for (b in w.blocks) {
        if ((catalog[b.id]?.base ?: 0.0) <= 0) {
            continue
        }
        for (s in b.sets) {
            if (s.done && (best == null || s.w > best.w)) {
                best = WeightedDone(b.id, s.w)
            }
        }
    }
    return best
}
fun nextTimeCopy(feel: String, w: Workout?, catalog: Map<String, Exercise> = EX): String {
    if (feel == "Easy") {
        val heavy = w?.let { heaviestWeightedDone(it, catalog) }
        if (heavy != null) {
            return "2.5 kg more on ${catalog.getValue(heavy.id).name.lowercase(Locale.ROOT)}."
        }
        if (w?.blocks?.any { b -> b.sets.any { it.done } } == true) {
            return "One more rep on each set."
        }
        return "A little more next time."
    }
    if (feel == "Hard") {
        return "Same weights, a little more rest."
    }
    return "Same weights. Aim for one more rep."
}
fun summaryNextFromWorkout(summary: Summary?, catalog: Map<String, Exercise> = EX): String = nextTimeCopy(summary?.feel ?: "Good", summary?.workoutSnap, catalog)
fun consumeNextBump(p: Profile, id: String): Profile {
    if (p.nextBump?.get(id) == null || p.nextBump[id] == 0.0) {
        return p
    }
    return p.copy(nextBump = (p.nextBump - id).takeIf { it.isNotEmpty() })
}
/** A null replacement deletes a set; invalid drafts and deleting the final set leave the profile intact. */
fun fixSet(p: Profile, id: String, historyIndex: Int, setIndex: Int, replacement: LiftSet?, today: LocalDate, catalog: Map<String, Exercise> = EX): Profile {
    val ex = catalog[id] ?: return p
    val h = p.history.getOrNull(historyIndex) ?: return p
    val sets = h.lifts?.get(id) ?: return p
    if (setIndex !in sets.indices || replacement == null && sets.size <= 1) {
        return p
    }
    // The prototype has no upper cap here (the steppers can log past any cap), so only reject nonsense.
    if (replacement != null && (!replacement.w.isFinite() || replacement.w < 0.0 || replacement.r < 1)) {
        return p
    }
    val changed = sets.toMutableList()
    if (replacement == null) {
        changed.removeAt(setIndex)
    } else {
        changed[setIndex] = replacement
    }
    val history = p.history.toMutableList()
    history[historyIndex] = recomputeSessionFromLifts(h.copy(lifts = h.lifts + (id to changed)), catalog)
    return recheckLiftPrs(recomputeBest(recomputeProfileTotals(p.copy(history = history)), id, catalog), id, today, catalog)
}
fun liftRows(p: Profile, id: String, today: LocalDate) = liftRows12Weeks(p, id, today)
fun gain(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX) = gain12Week(p, id, today, catalog)
fun biggestGain(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX) = biggestGain12Week(p, today, catalog)
fun setsPerMuscle(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX) = setsPerMuscle30(p, today, catalog)
fun lastWeekStats(p: Profile, today: LocalDate): LastWeekStats {
    val start = today.minusDays((today.dayOfWeek.value - 1).toLong()).minusWeeks(1)
    val end = start.plusWeeks(1).toString()
    val rows = p.history.filter { it.date >= start.toString() && it.date < end }
    return LastWeekStats("${fmtDate(start.toString())} to ${fmtDate(start.plusDays(6).toString())}", rows.map { it.date }.distinct().size, rows.sumOf { it.sets }, rows.sumOf { it.volume }, rows.sumOf { if (it.mins == 0) { 45 } else { it.mins } }, goalForWeek(p, start.toString(), today), rows.firstOrNull { it.prs > 0 }, weeksTrained(p, today, 12))
}

data class FixDraft(val hi: Int, val id: String, val pid: String, val setIdx: Int, val w: Double, val r: Int)

/** Pass null after dismissing a sheet; only the current sheet's draft is retained. */
fun loadFixDraft(p: Profile, id: String, hi: Int, previous: FixDraft? = null, catalog: Map<String, Exercise> = EX): FixDraft? {
    if (catalog[id] == null) {
        return null
    }
    val sets = p.history.getOrNull(hi)?.lifts?.get(id)?.takeIf { it.isNotEmpty() } ?: return null
    val keep = previous != null && previous.hi == hi && previous.id == id && previous.pid == p.id && previous.setIdx in sets.indices
    if (keep) {
        return previous
    }
    val set = sets.first()
    return FixDraft(hi, id, p.id, 0, set.w, set.r)
}

fun selectFixSet(p: Profile, draft: FixDraft, setIndex: Int): FixDraft? {
    if (p.id != draft.pid) {
        return null
    }
    val set = p.history.getOrNull(draft.hi)?.lifts?.get(draft.id)?.getOrNull(setIndex) ?: return null
    return draft.copy(setIdx = setIndex, w = set.w, r = set.r)
}

fun adjustFixDraft(draft: FixDraft, key: String, direction: Int, catalog: Map<String, Exercise> = EX): FixDraft {
    val ex = catalog[draft.id] ?: return draft
    if (key == "w") {
        return draft.copy(w = fixedOne(draft.w + direction * 2.5).coerceIn(0.0, 500.0))
    }
    return draft.copy(r = if (ex.hold) { (draft.r + direction * 5).coerceIn(5, 600) } else { (draft.r + direction).coerceIn(1, 100) })
}

/** The text inside the prototype warning card, without its presentation markup. */
fun liftFixWarning(p: Profile, draft: FixDraft, catalog: Map<String, Exercise> = EX): String {
    if ((catalog[draft.id]?.base ?: 0.0) <= 0) {
        return ""
    }
    val h = p.history.getOrNull(draft.hi) ?: return ""
    val old = h.lifts?.get(draft.id)?.getOrNull(draft.setIdx) ?: return ""
    val current = p.bests[draft.id] ?: 0.0
    var best: LiftSet? = null
    for (index in p.history.indices.sortedBy { p.history[it].date }) {
        val row = p.history[index]
        if (row.quiet) {
            continue
        }
        val sets = row.lifts?.get(draft.id) ?: continue
        val after = if (index == draft.hi) { sets.mapIndexed { i, set -> if (i == draft.setIdx) { LiftSet(draft.w, draft.r) } else { set } } } else { sets }
        val top = topSet(after) ?: continue
        val prior = best
        if (prior == null || top.w > prior.w || top.w == prior.w && top.r > prior.r) {
            best = top
        }
    }
    val t = best
    if (old.w >= current - 0.01 && t != null && t.w < current - 0.01) {
        return "This was your best. Fixing it puts your best back to ${recordNumber(t.w)} x ${t.r}."
    }
    if ((t?.w ?: 0.0) > current + 0.01) {
        return "This becomes your new best."
    }
    return ""
}

fun saveFixDraft(p: Profile, draft: FixDraft, today: LocalDate, catalog: Map<String, Exercise> = EX): Profile {
    if (p.id != draft.pid) {
        return p
    }
    return fixSet(p, draft.id, draft.hi, draft.setIdx, LiftSet(draft.w, draft.r), today, catalog)
}
