package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import kotlin.math.ceil
import kotlin.math.floor

data class SetLocation(val block: Int, val set: Int)
data class PersonalRecord(val id: String, val w: Double, val r: Int, val previous: Double)
data class MilestoneAward(val profile: Profile, val milestones: List<Milestone>)

/** Effects are descriptions for the UI. No timers or notifications run in the domain. */
data class WorkoutResult(
    val state: AppState,
    val newPrs: List<PersonalRecord> = emptyList(),
    val milestones: List<Milestone> = emptyList(),
    val restSeconds: Int? = null,
    val nextSet: SetLocation? = null,
    val undone: Boolean = false,
)

fun milestoneMet(m: Milestone, p: Profile, today: LocalDate): Boolean = when (m.id) {
    "first" -> p.history.isNotEmpty()
    "firstpr" -> p.totalPrs >= 1
    "weekgoal" -> weekGoalMetEver(p, today)
    "back" -> backAtIt(p)
    "s10" -> p.history.size >= 10
    "s25" -> p.history.size >= 25
    "tonne" -> p.totalVolume >= 10_000
    "explorer" -> p.history.flatMap { it.ex }.distinct().size >= 5
    else -> false
}

fun milestoneLeft(m: Milestone, p: Profile): String = when (m.id) {
    "first" -> if (p.history.isNotEmpty()) "" else "1 more session"
    "firstpr" -> "Beat a personal best"
    "weekgoal" -> "Train ${p.weekGoal} days in one week"
    "back" -> "Train after a 14 day break"
    "s10" -> "${(10 - p.history.size).coerceAtLeast(0)} more sessions"
    "s25" -> "${(25 - p.history.size).coerceAtLeast(0)} more sessions"
    "tonne" -> "${fmtK((10_000 - p.totalVolume).coerceAtLeast(0.0))} kg to go"
    "explorer" -> "${(5 - p.history.flatMap { it.ex }.distinct().size).coerceAtLeast(0)} more exercises"
    else -> ""
}

fun awardMilestones(p: Profile, today: LocalDate): MilestoneAward {
    val fresh = MILESTONES.filter { it.id !in p.milestones && milestoneMet(it, p, today) }
    return MilestoneAward(p.copy(milestones = p.milestones + fresh.map { it.id }), fresh)
}

private fun AppState.withProfile(p: Profile): AppState = copy(
    profiles = profiles.map { if (it.id == p.id) p else it },
)

fun startWorkout(
    state: AppState,
    today: LocalDate,
    nowMillis: Long,
    items: List<PlanItem>? = null,
): AppState {
    val settled = dropOthersWorkout(state)
    val p = settled.me() ?: return settled
    val catalog = exerciseMap(settled.custom)
    val plan = items ?: planFor(p, today, catalog)
    return settled.copy(workout = Workout(
        started = nowMillis,
        prevBests = p.bests,
        profileSnap = StateJson.encodeToString(p),
        quiet = isQuietDay(p, today),
        blocks = plan.map { WorkoutBlock(it.id, blockSetsFor(p, it, today, catalog)) },
    ))
}

/** Whose open workout this is: the profile in its snapshot. Null when there is none or it can't be read. */
fun workoutOwner(w: Workout?): Profile? = w?.profileSnap?.let { runCatching { StateJson.decodeFromString<Profile>(it) }.getOrNull() }

/** True when the open workout belongs to the person now training, so it can be resumed. */
fun hasOwnWorkout(state: AppState): Boolean = state.workout != null && workoutOwner(state.workout)?.id == state.current

/**
 * A saved workout outlives the app, so it can belong to someone other than the person now training. Starting a
 * new one drops it and puts its owner's profile back as it was before it began, as leaving it would.
 */
fun dropOthersWorkout(state: AppState): AppState {
    if (state.workout == null || hasOwnWorkout(state)) {
        return state
    }
    val snap = workoutOwner(state.workout)
    // Roll back only what ticking sets changes, so anything changed since (a removed PIN, a new theme) stays.
    val profiles = if (snap == null) {
        state.profiles
    } else {
        state.profiles.map {
            if (it.id != snap.id) {
                it
            } else {
                it.copy(
                    bests = snap.bests,
                    totalSets = snap.totalSets,
                    totalPrs = snap.totalPrs,
                    today = snap.today,
                    milestones = snap.milestones,
                    nextBump = snap.nextBump,
                )
            }
        }
    }
    return state.copy(profiles = profiles, workout = null)
}

fun workoutIds(w: Workout?): List<String> = w?.blocks?.map { it.id }.orEmpty()

data class WorkoutAddChoices(val fit: List<Exercise>, val other: List<Exercise>)

fun workoutAddChoices(state: AppState, query: String = ""): WorkoutAddChoices {
    val ids = workoutIds(state.workout)
    val q = query.trim().lowercase()
    val pool = exerciseCatalog(state.custom).filter { it.id !in ids && (q.isEmpty() || q in it.name.lowercase()) }
    val kit = kitOf(state.me())
    return WorkoutAddChoices(pool.filter { kitAllows(it, kit) }, pool.filterNot { kitAllows(it, kit) })
}

fun holdActiveOn(w: Workout?, bi: Int): Boolean = w?.hold?.bi == bi
fun stopHold(state: AppState): AppState = state.copy(workout = state.workout?.copy(hold = null))

/** The first open set in display order, as in revealNextSet. */
fun revealNextSet(w: Workout): SetLocation? {
    w.blocks.forEachIndexed { bi, b ->
        val si = b.sets.indexOfFirst { !it.done }
        if (si >= 0) {
            return SetLocation(bi, si)
        }
    }
    return null
}

private fun Workout.changeSet(bi: Int, si: Int, change: (WorkoutSet) -> WorkoutSet): Workout = copy(
    blocks = blocks.mapIndexed { i, b ->
        if (i == bi) b.copy(sets = b.sets.mapIndexed { j, s -> if (j == si) change(s) else s }) else b
    },
)

/** Rebuild tick effects from the saved profile in tick order, including ticks across midnight. */
fun reapplyDoneSetsQuiet(state: AppState, today: LocalDate): AppState {
    val w = state.workout ?: return state
    var p = restoreProfileSnap(state.me() ?: return state, w)
    val catalog = exerciseMap(state.custom)
    var replayed = w.copy(prs = 0, milestones = emptyList(), blocks = w.blocks.map { b ->
        b.copy(sets = b.sets.map { it.copy(pr = false) })
    })
    val ticks = w.blocks.flatMapIndexed { bi, b ->
        b.sets.mapIndexedNotNull { si, s -> if (s.done) SetLocation(bi, si) else null }
    }.sortedBy { w.blocks[it.block].sets[it.set].at ?: 0 }
    for (loc in ticks) {
        val b = replayed.blocks[loc.block]
        val s = b.sets[loc.set]
        val thisDay = s.day == today.toString()
        var t = todayOf(p, today)
        if (thisDay) {
            t = t.copy(sets = t.sets + 1)
        }
        p = p.copy(totalSets = p.totalSets + 1, today = t)
        val best = p.bests[b.id]
        if (!w.quiet && catalog.getValue(b.id).base > 0 && best != null && s.w > best) {
            p = p.copy(
                bests = p.bests + (b.id to s.w),
                totalPrs = p.totalPrs + 1,
                today = if (thisDay) t.copy(prs = t.prs + 1) else t,
            )
            replayed = replayed.changeSet(loc.block, loc.set) { it.copy(pr = true) }
                .copy(prs = replayed.prs + 1)
        }
    }
    val award = awardMilestones(p, today)
    return state.withProfile(award.profile).copy(workout = replayed.copy(milestones = award.milestones))
}

fun completeSet(state: AppState, bi: Int, si: Int, today: LocalDate): WorkoutResult {
    val w = state.workout ?: return WorkoutResult(state)
    val p0 = state.me() ?: return WorkoutResult(state)
    val block = w.blocks.getOrNull(bi) ?: return WorkoutResult(state)
    val s = block.sets.getOrNull(si) ?: return WorkoutResult(state)
    if (s.done) {
        var undone = w.changeSet(bi, si) { it.copy(done = false, pr = false) }
        if (holdActiveOn(w, bi)) {
            undone = undone.copy(hold = null)
        }
        return WorkoutResult(
            reapplyDoneSetsQuiet(state.copy(workout = undone), today),
            undone = true,
        )
    }
    var p = consumeNextBump(p0, block.id)
    val t = todayOf(p, today)
    p = p.copy(totalSets = p.totalSets + 1, today = t.copy(sets = t.sets + 1))
    val e = exerciseMap(state.custom).getValue(block.id)
    val previous = p.bests[block.id]
    val isPr = !w.quiet && e.base > 0 && previous != null && s.w > previous
    if (isPr) {
        p = p.copy(
            bests = p.bests + (block.id to s.w),
            totalPrs = p.totalPrs + 1,
            today = p.today!!.copy(prs = t.prs + 1),
        )
    }
    val award = awardMilestones(p, today)
    val changed = w.changeSet(bi, si) { it.copy(done = true, pr = isPr, at = w.seq + 1, day = today.toString()) }
        .copy(seq = w.seq + 1, prs = w.prs + if (isPr) 1 else 0, milestones = w.milestones + award.milestones)
    val last = bi == w.blocks.lastIndex && si == block.sets.lastIndex
    return WorkoutResult(
        state = state.withProfile(award.profile).copy(workout = changed),
        newPrs = if (isPr) listOf(PersonalRecord(block.id, s.w, s.r, previous!!)) else emptyList(),
        milestones = award.milestones,
        restSeconds = if (last) null else 60,
        nextSet = if (last) null else revealNextSet(changed),
    )
}

fun applyWkSwap(state: AppState, bi: Int, newId: String, today: LocalDate): AppState {
    val w = state.workout ?: return state
    val p = state.me() ?: return state
    val b = w.blocks.getOrNull(bi) ?: return state
    val catalog = exerciseMap(state.custom)
    if (newId !in catalog) {
        return state
    }
    val done = b.sets.filter { it.done }
    val undone = b.sets.filterNot { it.done }
    val hold = w.hold?.takeUnless { it.bi == bi }
    val blocks = w.blocks.toMutableList()
    if (done.isEmpty()) {
        blocks[bi] = WorkoutBlock(newId, blockSetsFor(p, PlanItem(newId, b.sets.size), today, catalog))
    } else {
        blocks[bi] = b.copy(sets = done)
        blocks.add(bi + 1, WorkoutBlock(newId, blockSetsFor(
            p, PlanItem(newId, undone.size.takeIf { it > 0 } ?: 1), today, catalog,
        )))
    }
    return state.copy(workout = w.copy(
        blocks = blocks.toList(),
        hold = if (done.isNotEmpty() && hold != null && hold.bi > bi) hold.copy(bi = hold.bi + 1) else hold,
    ))
}

fun addWorkoutExercise(state: AppState, id: String, today: LocalDate): AppState {
    val w = state.workout ?: return state
    val p = state.me() ?: return state
    val catalog = exerciseMap(state.custom)
    if (id !in catalog || id in workoutIds(w)) {
        return state
    }
    return state.copy(workout = w.copy(blocks = w.blocks + WorkoutBlock(
        id, blockSetsFor(p, PlanItem(id, 3), today, catalog),
    )))
}

fun adjustWorkoutValue(state: AppState, bi: Int, si: Int, key: String, delta: Int): AppState {
    val w = state.workout ?: return state
    val b = w.blocks.getOrNull(bi) ?: return state
    val s = b.sets.getOrNull(si) ?: return state
    if (s.done || (w.hold?.bi == bi && w.hold.si == si)) {
        return state
    }
    val e = exerciseMap(state.custom).getValue(b.id)
    val changed = when (key) {
        "w" -> s.copy(w = fixedOne(s.w + delta * 2.5).coerceAtLeast(0.0))
        "r" -> s.copy(r = if (e.hold) (s.r + delta * 5).coerceIn(5, 300) else (s.r + delta).coerceAtLeast(1))
        else -> s
    }
    return state.copy(workout = w.changeSet(bi, si) { changed })
}

private fun parseJsFloat(raw: String): Double? = Regex(
    "^[+-]?(?:Infinity|(?:[0-9]+\\.?[0-9]*|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?)",
).find(raw.trimStart())?.value?.toDoubleOrNull()

fun setWorkoutValue(state: AppState, bi: Int, si: Int, key: String, raw: String): AppState {
    val w = state.workout ?: return state
    val s = w.blocks.getOrNull(bi)?.sets?.getOrNull(si) ?: return state
    if (s.done) {
        return state
    }
    val value = parseJsFloat(raw)
    val changed = when (key) {
        "w" -> s.copy(w = ((floor((value ?: s.w) * 2 + 0.5)) / 2).coerceIn(0.0, 500.0))
        "r" -> s.copy(r = floor((value ?: s.r.toDouble()) + 0.5).coerceIn(1.0, 100.0).toInt())
        else -> s
    }
    return state.copy(workout = w.changeSet(bi, si) { changed })
}

fun startHoldCountdown(state: AppState, bi: Int, si: Int, nowMillis: Long): AppState {
    val w = state.workout ?: return state
    val s = w.blocks.getOrNull(bi)?.sets?.getOrNull(si) ?: return state
    if (s.done) {
        return state
    }
    return state.copy(workout = w.copy(hold = Hold(bi, si, s.r, s.r, nowMillis)))
}

fun finishHoldSet(state: AppState, bi: Int, si: Int, seconds: Int, today: LocalDate): WorkoutResult {
    val w = state.workout ?: return WorkoutResult(state)
    val next = w.changeSet(bi, si) { it.copy(r = seconds.coerceAtLeast(1)) }.copy(hold = null)
    return completeSet(state.copy(workout = next), bi, si, today)
}

fun stopHoldEarly(state: AppState, bi: Int, si: Int, today: LocalDate, nowMillis: Long): WorkoutResult {
    val h = state.workout?.hold ?: return WorkoutResult(state)
    if (h.bi != bi || h.si != si) {
        return WorkoutResult(state)
    }
    val seconds = floor((nowMillis - h.started) / 1000.0).toInt().coerceAtMost(h.target).coerceAtLeast(1)
    return finishHoldSet(state, bi, si, seconds, today)
}

fun advanceHold(state: AppState, today: LocalDate, nowMillis: Long): WorkoutResult {
    val w = state.workout ?: return WorkoutResult(state)
    val h = w.hold ?: return WorkoutResult(state)
    val left = ceil(h.target - (nowMillis - h.started) / 1000.0).toInt().coerceAtLeast(0)
    return if (left == 0) finishHoldSet(state, h.bi, h.si, h.target, today)
    else WorkoutResult(state.copy(workout = w.copy(hold = h.copy(left = left))))
}

data class WorkoutProgress(val done: Int, val total: Int) {
    val open: Int get() = total - done
    val canFinish: Boolean get() = done > 0
    val needsConfirmation: Boolean get() = open > 0
    val buttonLabel: String get() = if (canFinish) "Finish, $done set${if (done == 1) "" else "s"} logged" else "Tick a set to finish"
    val confirmTitle: String get() = "Finish with $done of $total sets?"
    val confirmMessage: String get() = "The $open open set${if (open == 1) "" else "s"} won't be saved."
}

fun workoutProgress(w: Workout): WorkoutProgress = WorkoutProgress(
    w.blocks.sumOf { b -> b.sets.count { it.done } }, w.blocks.sumOf { it.sets.size },
)

fun leaveWorkout(state: AppState): AppState {
    val p = state.me() ?: return state.copy(workout = null)
    return state.withProfile(restoreProfileSnap(p, state.workout)).copy(workout = null)
}

fun finishWorkout(state: AppState, today: LocalDate, nowMillis: Long, hour: Int): AppState {
    val w = state.workout?.copy(hold = null) ?: return state
    var p = state.me() ?: return state
    val catalog = exerciseMap(state.custom)
    val done = w.blocks.flatMap { b -> b.sets.filter { it.done }.map { b.id to it } }
    val volume = done.sumOf { (_, s) -> s.w * s.r }
    val reps = done.sumOf { it.second.r }
    val mins = Math.round((nowMillis - w.started) / 60_000.0).toInt().coerceAtLeast(1)
    val lifts = linkedMapOf<String, List<LiftSet>>()
    val prBy = linkedMapOf<String, Int>()
    for ((id, s) in done.sortedBy { it.second.at ?: 0 }) {
        lifts[id] = lifts[id].orEmpty() + LiftSet(s.w, s.r)
        if (s.pr) {
            prBy[id] = (prBy[id] ?: 0) + 1
        }
    }
    p = p.copy(
        today = todayOf(p, today).copy(finished = true),
        totalVolume = p.totalVolume + volume,
        history = p.history + Session(
            date = today.toString(), ex = done.map { it.first }.distinct(), sets = done.size,
            volume = volume, prs = w.prs, hour = hour, goal = p.weekGoal, mins = mins,
            lifts = lifts.toMap(), prBy = prBy.toMap(), quiet = w.quiet,
        ),
    )
    val award = awardMilestones(p, today)
    val top = done.filter { catalog.getValue(it.first).base > 0 && it.second.pr }.maxByOrNull { it.second.w }
    val previous = top?.let { w.prevBests[it.first] }
    val summary = Summary(
        heroNum = top?.second?.w ?: if (volume > 0) volume else reps.toDouble(),
        heroIsVolume = top == null && volume > 0,
        heroUnit = if (top != null) "kg ${catalog.getValue(top.first).name.lowercase()}, your best"
            else if (volume > 0) "kg moved this session" else "reps this session",
        heroNote = if (top != null && previous != null && previous != 0.0)
            "Up ${number(fixedOne(top.second.w - previous))} kg on your last best" else "",
        sets = done.size, reps = reps, volume = volume, mins = mins, prs = w.prs,
        milestones = w.milestones + award.milestones, weekDone = trainedThisWeek(p, today),
        weekGoal = p.weekGoal, workoutSnap = w,
    )
    return state.withProfile(award.profile).copy(workout = null, summary = summary)
}

fun setSummaryFeel(state: AppState, feel: String): AppState = state.copy(summary = state.summary?.copy(feel = feel))

fun completeSummary(state: AppState, today: LocalDate): AppState {
    val p = state.me() ?: return state.copy(summary = null)
    val summary = state.summary ?: return state
    if (p.history.isEmpty()) {
        return state.copy(summary = null)
    }
    val catalog = exerciseMap(state.custom)
    val heavy = summary.workoutSnap?.let { heaviestWeightedDone(it, catalog) }
    return state.withProfile(p.copy(
        history = p.history.dropLast(1) + p.history.last().copy(feel = summary.feel),
        nextHint = NextHint("Next time: ${summaryNextFromWorkout(summary, catalog)}", today.toString()),
        nextBump = if (summary.feel == "Easy" && heavy != null) mapOf(heavy.id to 2.5) else null,
    )).copy(summary = null)
}
