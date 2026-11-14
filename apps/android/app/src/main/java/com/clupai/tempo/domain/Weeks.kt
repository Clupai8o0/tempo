package com.clupai.tempo.domain

import com.clupai.tempo.data.Profile
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeFormatterBuilder
import java.time.format.FormatStyle
import java.time.chrono.IsoChronology
import java.time.temporal.ChronoUnit
import java.util.Locale

fun dayKey(date: LocalDate): String = date.toString()
fun addDays(key: String, n: Int): String = LocalDate.parse(key).plusDays(n.toLong()).toString()
fun isoWeekday(key: String): Int = LocalDate.parse(key).dayOfWeek.value
fun weekStart(key: String): String = addDays(key, 1 - isoWeekday(key))
fun dateForIsoWeekday(n: Int, today: LocalDate): String = addDays(weekStart(today.toString()), n - 1)
fun formatDayMonth(key: String, locale: Locale = Locale.getDefault(), short: Boolean = false): String {
    val localized = DateTimeFormatterBuilder.getLocalizedDateTimePattern(
        FormatStyle.LONG, null, IsoChronology.INSTANCE, locale
    )
    // Quoted literals are separate from date fields: a literal 'd' is never a day token.
    val tokens = Regex("'(''|[^'])*'|[A-Za-z]+|[^A-Za-z']+|''")
        .findAll(localized).map { it.value }.toList()
    fun isDayMonth(token: String): Boolean = token.firstOrNull() in listOf('M', 'L', 'd') &&
        token.all { it == token.first() }
    val first = tokens.indexOfFirst(::isDayMonth)
    val last = tokens.indexOfLast(::isDayMonth)
    val pattern = buildString {
        for (index in first..last) {
            val token = tokens[index]
            when {
                token.all { it == 'M' || it == 'L' } -> {
                    // East Asian localized patterns already supply the month unit after numeric M.
                    val suffix = tokens.getOrNull(index + 1).orEmpty()
                    append(if ('月' in suffix || '월' in suffix) "M" else if (short) "MMM" else "MMMM")
                }
                token.all { it == 'd' } -> append("d")
                else -> append(token)
            }
        }
        // Keep an adjacent day unit (日/일), while discarding separators leading to the year.
        val suffix = tokens.getOrNull(last + 1).orEmpty()
        val literal = suffix.removeSurrounding("'")
        val unit = literal.takeWhile { it.code > 127 && !it.isWhitespace() }
        if (unit.isNotEmpty()) {
            append("'").append(unit.replace("'", "''")).append("'")
        }
    }

    return LocalDate.parse(key).format(DateTimeFormatter.ofPattern(pattern, locale))
}

fun fmtLongDate(key: String, locale: Locale = Locale.getDefault(), short: Boolean = false): String =
    formatDayMonth(key, locale, short)

fun weekRangeSub(today: LocalDate, locale: Locale = Locale.getDefault()): String {
    val start = LocalDate.parse(weekStart(today.toString()))
    val end = start.plusDays(6)
    val first = if (start.month == end.month) start.dayOfMonth.toString() else fmtLongDate(start.toString(), locale)
    return "$first to ${fmtLongDate(end.toString(), locale)}"
}

fun daysInWeekGoal(p: Profile, weekKey: String): Int = p.history.filter { it.date >= weekKey && it.date < addDays(weekKey, 7) }.map { it.date }.distinct().size
fun trainedThisWeek(p: Profile, today: LocalDate): Int = daysInWeekGoal(p, weekStart(today.toString()))
fun goalForWeek(p: Profile, weekKey: String, today: LocalDate): Int {
    if (weekKey == weekStart(today.toString())) {
        return p.weekGoal
    }
    return p.history.lastOrNull { it.date >= weekKey && it.date < addDays(weekKey, 7) && it.goal != null && it.goal != 0 }?.goal ?: p.weekGoal
}
fun weekGoalMetEver(p: Profile, today: LocalDate): Boolean = p.history.map { weekStart(it.date) }.distinct().any { daysInWeekGoal(p, it) >= goalForWeek(p, it, today) }
fun weeksTrained(p: Profile, today: LocalDate, n: Int = 12): Int = (0 until n).count { i ->
    val start = addDays(weekStart(today.toString()), -7 * i)
    p.history.any { it.date >= start && it.date < addDays(start, 7) }
}
fun backAtIt(p: Profile): Boolean = p.history.sortedBy { it.date }.zipWithNext().any { (a, b) -> ChronoUnit.DAYS.between(LocalDate.parse(a.date), LocalDate.parse(b.date)) >= 14 }
fun daysSinceLastSession(p: Profile, today: LocalDate): Int? = p.history.lastOrNull()?.let { ChronoUnit.DAYS.between(LocalDate.parse(it.date), today).toInt() }
fun weekHasPlan(p: Profile): Boolean = p.week.values.any { it.isNotEmpty() }
fun todayWeekPlanned(p: Profile, today: LocalDate): Boolean = !p.week[isoWeekday(today.toString()).toString()].isNullOrEmpty()
fun todayWeekRest(p: Profile, today: LocalDate): Boolean = weekHasPlan(p) && !todayWeekPlanned(p, today)
fun weekPlanSummary(p: Profile): String = if (!weekHasPlan(p)) "Not planned yet" else (1..7).filter { !p.week[it.toString()].isNullOrEmpty() }.joinToString(", ") { ISO_SHORT[it - 1] }
fun planFromWeekToday(p: Profile, today: LocalDate) = p.week[isoWeekday(today.toString()).toString()]?.let { id -> p.plans.find { it.id == id } }
