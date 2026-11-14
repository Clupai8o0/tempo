package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.math.BigDecimal
import java.math.RoundingMode
import kotlin.math.floor

fun number(value: Double): String = if (value % 1.0 == 0.0) value.toLong().toString() else value.toString()

/** Number.toFixed rounds the actual binary double, including ties such as 2.55 -> 2.5. */
fun fixed(value: Double, places: Int): String = BigDecimal(value).setScale(places, RoundingMode.HALF_UP).toPlainString()
fun fixedOne(value: Double): Double = fixed(value, 1).toDouble()

fun fmtK(value: Double): String = if (value >= 1000) {
    fixed(value / 1000, if (value >= 10000) 0 else 1) + "k"
} else {
    floor(value + 0.5).toLong().toString()
}
fun cap(value: String): String = value.take(1).uppercase() + value.drop(1)
fun pronoun(p: Profile, kind: String): String {
    val set = PRONOUNS[p.pronouns]
    return set?.get(kind) ?: if (kind == "poss") "${p.name}'s" else p.name
}
fun ownerName(state: AppState): String = state.profiles.find { it.id == state.owner }?.name ?: "the account owner"
fun trainingSince(p: Profile, locale: Locale = Locale.getDefault()): String {
    val first = p.history.minByOrNull { it.date } ?: return "New here"
    val month = LocalDate.parse(first.date).format(DateTimeFormatter.ofPattern("LLLL", locale))
    return "Training since $month"
}

fun heroExercise(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX): Exercise {
    if (p.figures == "all") {
        val images = catalog.values.filter { it.img != null }
        if (images.isNotEmpty()) {
            return images[today.dayOfMonth % images.size]
        }
    }
    val figure = HERO_FIGURE[p.identity] ?: "older"
    val usual = HERO_FOR[p.identity] ?: "swing"
    val planned = sessionPlan(p, today).items.map { it.id }.filter { it in HERO_ART }
    val lift = if (planned.isEmpty() || usual in planned) usual else planned.first()
    val ex = catalog[lift] ?: catalog[usual] ?: EX.getValue("swing")
    return HERO_ART[ex.id]?.let { ex.copy(img = "$it-$figure") } ?: ex
}
fun weekLine(p: Profile, today: LocalDate): String = "Trained in ${weeksTrained(p, today, 12)} of the last 12 weeks."
data class GoalLine(val head: String, val sub: String?, val done: Int, val target: Int)
fun goalLine(p: Profile, line: String?, today: LocalDate): GoalLine {
    val done = trainedThisWeek(p, today)
    return if (onBreak(p, today)) {
        GoalLine("Week goal paused", "Nothing is counting against you.", done, p.weekGoal)
    } else {
        GoalLine(if (done >= p.weekGoal) "Week goal hit" else "$done of ${p.weekGoal} this week", line, done, p.weekGoal)
    }
}
fun blockHint(p: Profile, w: Workout, b: WorkoutBlock, catalog: Map<String, Exercise> = EX): String {
    val e = catalog.getValue(b.id)
    return when {
        e.hold -> "Timed hold, tap play to start"
        w.quiet && e.base > 0 -> "Records stay quiet today."
        e.base > 0 -> "Best ${p.bests[b.id]?.let(::number) ?: "undefined"} kg. Add 2.5 for a new one."
        else -> "Bodyweight, count the reps"
    }
}
fun latestMilestones(p: Profile, n: Int = 3): List<Milestone> {
    val earned = MILESTONES.filter { it.id in p.milestones }
    return (if (n == 0) earned else earned.takeLast(n.coerceAtLeast(0))).reversed()
}

data class HomeCopy(
    val greeting: String,
    val title: String,
    val meta: String,
    val goal: String,
    val startLabel: String,
    val nextHint: String?,
    val gapBack: Boolean,
)

fun homeCopy(p: Profile, today: LocalDate, hour: Int, catalog: Map<String, Exercise> = EX): HomeCopy {
    val t = todayOf(p, today)
    val dayOne = p.history.isEmpty()
    val plan = planFor(p, today, catalog)
    val rest = todayWeekRest(p, today)
    val fromWeek = planFromWeekToday(p, today) != null
    val gapBack = (daysSinceLastSession(p, today) ?: -1) >= 14
    val kitNote = if (p.kit.isNotEmpty()) ", picked for ${p.kit.joinToString(", ").lowercase()}" else ""
    val meta = when {
        t.finished -> "Done for today. Go again if you like."
        dayOne -> "Easy. ${plan.size} moves, ${planMinutes(plan.size)} minutes$kitNote"
        rest -> "Planned rest. Train anyway if you like."
        fromWeek -> "From your plan. ${plan.size} exercises, about ${planMinutes(plan.size)} minutes"
        gapBack -> "Welcome back. Start light today."
        else -> "${plan.size} exercises, about ${plan.size * 11} minutes"
    }
    val startLabel = when {
        rest && !dayOne -> "Train anyway"
        dayOne -> "See the session"
        t.finished -> "Train again"
        else -> "Start workout"
    }
    return HomeCopy(
        greeting = if (hour < 12) "Morning" else if (hour < 18) "Afternoon" else "Evening",
        title = if (rest) "Rest day" else sessionPlan(p, today).name,
        meta = meta,
        goal = if (dayOne) "Your goal: ${p.weekGoal} days a week. Change it anytime." else weekLine(p, today),
        startLabel = startLabel,
        nextHint = p.nextHint?.takeIf { it.date < today.toString() }?.text,
        gapBack = gapBack,
    )
}
