package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlinx.serialization.encodeToString

/** Int overflow and unsigned shifts deliberately reproduce Math.imul and >>>. */
fun mulberry(initialSeed: Int): () -> Double {
    var seed = initialSeed
    return {
        seed += 0x6d2b79f5
        var t = (seed xor (seed ushr 15)) * (1 or seed)
        t = (t + (t xor (t ushr 7)) * (61 or t)) xor t
        ((t xor (t ushr 14)).toLong() and 0xffffffffL).toDouble() / 4294967296.0
    }
}

fun pushSession(p: Profile, date: String, rnd: () -> Double, pool: List<String>, custom: List<Exercise> = emptyList()): Profile {
    val catalog = exerciseMap(custom)
    val ex = pool.filter { rnd() > 0.45 }.take(3 + floor(rnd() * 2).toInt()).toMutableList()
    if (ex.size < 2) {
        ex.addAll(listOf("squat", "pushup"))
    }
    val volume = floor(2500 + rnd() * 6500 + 0.5)
    val prs = if (rnd() > 0.82) 1 else 0
    val row = Session(date, ex, ex.size * 3, volume, prs, 6 + floor(rnd() * 13).toInt(), p.weekGoal, 30 + (volume.toInt() % 31))
    val bests = p.bests.toMutableMap()
    if (prs != 0) {
        ex.find { (catalog[it]?.base ?: 0.0) > 0 }?.let { bests[it] = (bests[it] ?: 0.0) + 2.5 }
    }
    return p.copy(
        history = p.history + row,
        totalSets = p.totalSets + row.sets,
        totalPrs = p.totalPrs + prs,
        totalVolume = p.totalVolume + volume,
        bests = bests,
    )
}

data class SeedProfileOptions(
    val id: String,
    val name: String,
    val identity: String,
    val pronouns: String,
    val avatar: String,
    val theme: String,
    val goal: String,
    val weekGoal: Int,
    val seed: Int,
    val rate: Double = 0.45,
    val missWeek: Int = 4,
    val gap: Boolean = false
)

fun seedProfile(o: SeedProfileOptions, today: LocalDate): Profile {
    val rnd = mulberry(o.seed)
    var p = Profile(
        id = o.id,
        name = o.name,
        identity = o.identity,
        pronouns = o.pronouns,
        avatar = o.avatar,
        theme = o.theme,
        goal = o.goal,
        weekGoal = o.weekGoal,
        bests = EXERCISES.associate { it.id to it.base },
    )
    val pool = listOf("squat", "deadlift", "pushup", "swing", "press", "pullup", "bench", "rdl", "row")
    if (o.gap) {
        for (d in 70 downTo 55) {
            if (rnd() > 0.35) {
                p = pushSession(p, today.minusDays(d.toLong()).toString(), rnd, pool)
            }
        }
        p = pushSession(p, today.minusDays(2).toString(), rnd, pool)
    } else {
        val ws = today.minusDays((today.dayOfWeek.value - 1).toLong())
        for (w in 0 until 12) {
            if (w == o.missWeek) {
                continue
            }
            if (w > 0 && rnd() > o.rate) {
                continue
            }
            var targetDays = minOf(p.weekGoal, 2 + floor(rnd() * 2).toInt())
            if (w == 0 && o.id == "maya") {
                targetDays = 1
            }
            val used = mutableSetOf<Int>()
            repeat(targetDays) {
                var off = if (w == 0 && o.id == "maya") 0 else floor(rnd() * 7).toInt()
                var guard = 0
                while (guard < 7 && off in used) {
                    off = (off + 1) % 7
                    guard++
                }
                used.add(off)
                val day = ws.minusWeeks(w.toLong()).plusDays(off.toLong())
                if (day < today) {
                    p = pushSession(p, day.toString(), rnd, pool)
                }
            }
        }
    }
    p = synthLifts(p.copy(history = p.history.sortedBy { it.date }))
    return p.copy(milestones = MILESTONES.filter { milestoneMet(it, p, today) }.map { it.id })
}

fun demoProfiles(today: LocalDate): List<Profile> = listOf(
    SeedProfileOptions("maya", "Maya", "woman", "she/her", "avatar-woman", "tide", "Strength", 3, 11, 1.0),
    SeedProfileOptions("theo", "Theo", "man", "he/him", "avatar-man", "bloom", "Fitness", 4, 23, 0.85),
    SeedProfileOptions("rae", "Rae", "nonbinary", "they/them", "avatar-nb", "aurora", "Skills", 3, 37, 0.95),
    SeedProfileOptions("june", "June", "woman", "she/her", "avatar-older", "dawn", "Consistency", 2, 51, gap = true)
).map { seedProfile(it, today) }

/** JS folds in doubles (precision drops past 2^53), then `|0` wraps to Int32. Matches it exactly. */
fun synthSeed(id: String): Int = id.fold(7.0) { a, c -> a * 31 + c.code }.rem(4294967296.0).toLong().toInt()

fun synthLifts(p: Profile, custom: List<Exercise> = emptyList()): Profile {
    if (p.history.none { it.lifts == null }) {
        return p
    }
    val rnd = mulberry(synthSeed(p.id))
    val sorted = p.history.indices.sortedBy { p.history[it].date }
    val lifts = p.history.map { (it.lifts ?: emptyMap()).toMutableMap() }
    for (e in exerciseCatalog(custom)) {
        val mine = sorted.filter { e.id in p.history[it].ex && e.id !in lifts[it] }
        mine.forEachIndexed { i, index ->
            val toEnd = mine.size - 1 - i
            val dip = if (toEnd > 0 && rnd() > 0.72) 1 else 0
            val top = if (e.base > 0) {
                val best = p.bests[e.id]?.takeIf { it != 0.0 } ?: e.base
                max(floor(best * 0.5 / 2.5 + 0.5) * 2.5, best - 2.5 * (ceil(toEnd * 0.35) + dip))
            } else if (e.hold) {
                max(20.0, e.reps - 5 * (ceil(toEnd * 0.3) + dip))
            } else {
                max(3.0, e.reps + 2 - ceil(toEnd * 0.3) - dip)
            }
            val w = if (e.base > 0) top else 0.0
            val r = if (e.base > 0) e.reps else top.toInt()
            lifts[index][e.id] = listOf(LiftSet(w, r), LiftSet(w, r), LiftSet(w, max(1, r - if (rnd() > 0.5) { if (e.hold) 5 else 1 } else 0)))
        }
    }
    val catalog = exerciseMap(custom)
    val history = p.history.mapIndexed { i, h ->
        val volume = lifts[i].entries.sumOf { (id, sets) -> if ((catalog[id]?.base ?: 0.0) > 0) sets.sumOf { it.w * it.r } else 0.0 }
        h.copy(lifts = lifts[i].toMap(), volume = volume, sets = lifts[i].values.sumOf { it.size })
    }
    return p.copy(history = history, totalVolume = history.sumOf { it.volume }, totalSets = history.sumOf { it.sets })
}

fun restoreProfileSnap(profile: Profile, workout: Workout?): Profile = workout?.profileSnap?.let { StateJson.decodeFromString<Profile>(it) } ?: profile

data class ProfileExport(val filename: String, val json: String)
fun exportProfileFilename(p: Profile): String = "tempo-${p.name.lowercase().replace(Regex("\\s+"), "-")}.json"

fun exportProfileData(p: Profile): String = kotlinx.serialization.json.Json(StateJson) {
    prettyPrint = true
    prettyPrintIndent = "  "
}.encodeToString(p)

fun exportProfile(p: Profile): ProfileExport = ProfileExport(exportProfileFilename(p), exportProfileData(p))
