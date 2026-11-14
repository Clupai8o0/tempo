package com.clupai.tempo.domain

import com.clupai.tempo.data.Exercise
import com.clupai.tempo.data.LiftSet
import com.clupai.tempo.data.Profile
import java.time.LocalDate
import java.time.format.TextStyle
import java.util.Locale

/** Computed chart geometry is kept separate from drawing and animation. */
data class VolumeWeek(val label: String, val vol: Double, val now: Boolean, val height: Double, val showValue: Boolean)
data class WeeklyVolume(val weeks: List<VolumeWeek>, val max: Double, val peak: Int)
data class TrainingCell(val date: String, val on: Boolean, val lite: Boolean, val today: Boolean, val future: Boolean)
data class TrainingCalendar(val liteCut: Double, val cells: List<TrainingCell>)
data class MonthStats(val sessions: Int, val volume: Double)
data class MuscleProgress(val name: String, val sets: Int, val fill: String)
data class ProgressData(val empty: Boolean, val month: MonthStats, val weekly: WeeklyVolume, val calendar: TrainingCalendar, val weeksTrained: Int, val statement: String, val muscles: List<MuscleProgress>, val lightestMuscle: String, val muscleNote: String)
data class ChartPoint(val x: Double, val y: Double)
data class LiftChart(val width: Int = 332, val height: Int = 184, val points: List<ChartPoint>, val values: List<Double>, val startLabel: String, val endLabel: String, val unit: String, val accessibleLabel: String)
data class LiftDetail(val sessions: Int, val rows: List<LiftRow>, val best: LiftRow?, val bestSet: LiftSet?, val most: LiftRow?, val mostValue: Double, val chart: LiftChart?)
data class ReceiptCopy(val eyebrow: String, val days: String, val sets: String, val volume: String, val time: String, val best: String, val foot: String)

fun weeklyVolume(p: Profile, today: LocalDate): WeeklyVolume {
    val monday = LocalDate.parse(weekStart(today.toString()))
    val volumes = (7 downTo 0).map { ago ->
        val start = monday.minusWeeks(ago.toLong()).toString()
        val end = monday.minusWeeks(ago.toLong()).plusWeeks(1).toString()
        p.history.filter { it.date >= start && it.date < end }.sumOf { it.volume }
    }
    val max = maxOf(volumes.maxOrNull() ?: 0.0, 1.0)
    val peak = volumes.indexOfFirst { it == max }
    return WeeklyVolume(volumes.mapIndexed { i, volume ->
        val now = i == 7
        val height = if (volume != 0.0) { maxOf(5.0, volume / max * 124) } else { 0.0 }
        VolumeWeek(if (now) { "Now" } else { "${7 - i}w" }, volume, now, height, height != 0.0 && (now || i == peak))
    }, max, peak)
}

fun trainingCalendar(p: Profile, today: LocalDate): TrainingCalendar {
    val days = p.history.groupBy { it.date }.mapValues { (_, rows) -> rows.sumOf { it.volume } }
    val volumes = p.history.map { it.volume }.sorted()
    val cut = if (volumes.isEmpty()) { 0.0 } else { volumes[volumes.size / 2] }
    val monday = LocalDate.parse(weekStart(today.toString()))
    return TrainingCalendar(cut, (-28..6).map { offset ->
        val date = monday.plusDays(offset.toLong())
        val value = days[date.toString()]
        TrainingCell(date.toString(), value != null, value != null && value < cut, date == today, date > today)
    })
}

fun progressData(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX, locale: Locale = Locale.getDefault()): ProgressData {
    val rows = p.history.filter { it.date >= today.minusDays(30).toString() }
    val month = MonthStats(rows.size, rows.sumOf { it.volume })
    val weeks = weeksTrained(p, today, 12)
    val gain = biggestGain12Week(p, today, catalog)
    val statement = if (p.history.isEmpty()) {
        "Your first session starts this page."
    } else if (gain != null) {
        val first = liftRows12Weeks(p, gain.id, today).first { !it.h.quiet }
        val monthName = LocalDate.parse(first.date).month.getDisplayName(TextStyle.FULL_STANDALONE, locale)
        "${gain.name} is up ${number(gain.gain)} kg since $monthName. You trained in $weeks of the last 12 weeks."
    } else if (month.sessions > 0) {
        "${month.sessions} session${if (month.sessions == 1) { "" } else { "s" }} and ${fmtK(month.volume)} kg moved in the last 30 days. You trained in $weeks of the last 12 weeks."
    } else {
        "Nothing logged yet. Finish one workout and this page starts filling in."
    }
    val counts = setsPerMuscle30(p, today, catalog)
    val max = maxOf(counts.values.maxOrNull() ?: 0, 1)
    val muscles = PROG_MUSCLES.map { muscle ->
        val count = counts.getValue(muscle)
        MuscleProgress(muscle, count, fixed(count.toDouble() / max, 3))
    }
    val lightest = PROG_MUSCLES.minByOrNull { counts.getValue(it) } ?: "Legs"
    val note = if (counts.values.any { it > 0 }) { "$lightest are light this month." } else { "" }
    return ProgressData(p.history.isEmpty(), month, weeklyVolume(p, today), trainingCalendar(p, today), weeks, statement, muscles, lightest, note)
}

fun liftChart(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX, locale: Locale = Locale.getDefault()): LiftChart? {
    val ex = catalog[id] ?: return null
    val rows = liftRows12Weeks(p, id, today)
    if (rows.size < 2) {
        return null
    }
    val values = rows.map { row ->
        val set = topSet(row.sets)!!
        if (ex.base > 0) { set.w } else { set.r.toDouble() }
    }
    val min = values.min()
    val max = values.max()
    val pad = if (max == min) { 1.0 } else { 0.0 }
    val range = maxOf(max - min + pad, 0.5)
    val points = values.mapIndexed { i, value -> ChartPoint(8.0 + 316.0 * (i.toDouble() / (values.size - 1)), 152.0 - (value - min) / range * 116.0) }
    val start = LocalDate.parse(rows.first().date).month.getDisplayName(TextStyle.SHORT, locale)
    val end = LocalDate.parse(rows.last().date).month.getDisplayName(TextStyle.SHORT, locale)
    val unit = if (ex.base > 0) { "kg" } else if (ex.hold) { "seconds" } else { "reps" }
    return LiftChart(points = points, values = values, startLabel = start, endLabel = end, unit = unit, accessibleLabel = "${ex.name} best set from ${number(values.first())} $unit in $start to ${number(values.last())} $unit in $end")
}

fun liftDetail(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX, locale: Locale = Locale.getDefault()): LiftDetail? {
    if (catalog[id] == null) {
        return null
    }
    val all = liftHistory(p, id)
    val best = bestLiftRow(p, id)
    var most: LiftRow? = null
    var mostValue = 0.0
    for (row in all) {
        val value = sessionVolume(id, row.sets, catalog)
        if (value > mostValue) {
            most = row
            mostValue = value
        }
    }
    return LiftDetail(all.size, all.asReversed().take(12), best, best?.let { topSet(it.sets) }, most, mostValue, liftChart(p, id, today, catalog, locale))
}

fun receiptCopy(p: Profile, today: LocalDate, locale: Locale = Locale.getDefault()): ReceiptCopy {
    val stats = lastWeekStats(p, today)
    val start = LocalDate.parse(weekStart(today.toString())).minusWeeks(1)
    val label = "${fmtDate(start.toString(), locale)} to ${fmtDate(start.plusDays(6).toString(), locale)}"
    val hours = stats.mins / 60
    val time = "${if (hours != 0) { "$hours h " } else { "" }}${stats.mins % 60} min"
    val foot = "${if (stats.days >= stats.goal) { "Goal met." } else { "A short week still counts." }} Trained in ${stats.w12} of the last 12 weeks."
    return ReceiptCopy("Week of $label", "${stats.days} of ${stats.goal}", stats.sets.toString(), "${fmtK(stats.volume)} kg", time, if (stats.best != null) { "Had a new best" } else { "No new bests" }, foot)
}
