package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate

fun kitAllows(ex: Exercise, kit: List<String>): Boolean {
    if ("Seated setup" in kit) {
        return ex.tag == "Seated friendly" || ex.id in SEATED_IDS
    }
    if ("Full gym" in kit) {
        return true
    }
    val eq = ex.equip.lowercase()
    val floor = eq == "bodyweight" && ex.id != "pullup"
    return ("Home dumbbells" in kit && (floor || "dumbbell" in eq)) || (("Bands" in kit || "No equipment" in kit) && floor)
}
fun planMinutes(n: Int): Int = 5 * Math.round(n * 1.5).toInt()
fun starterPlan(trainGoal: String?, kit: List<String>, catalog: Map<String, Exercise> = EX): Plan {
    val key = GOAL_KEY[trainGoal] ?: "back"
    val order = if ("Seated setup" in kit) SEATED_IDS else GOAL_ORDER.getValue(key)
    return Plan(name = if (key == "back") "Full body, easy" else "Full body", items = order.filter { kitAllows(catalog.getValue(it), kit) }.take(4).map { PlanItem(it, 3) })
}
fun starterPlan(trainGoal: String?, kit: String, catalog: Map<String, Exercise> = EX): Plan = starterPlan(trainGoal, listOf(kit), catalog)
fun sessionPlan(p: Profile, today: LocalDate): Plan = planFromWeekToday(p, today)?.let { Plan(name = it.name, items = it.items) } ?: p.plan ?: TEMPLATE
fun planFor(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX): List<PlanItem> {
    val original = sessionPlan(p, today).items
    val base = if (hurtActive(p, today)) hurtApplyItems(p, original, catalog).items else original
    val extra = p.today?.takeIf { it.date == today.toString() }?.extra ?: emptyList()
    return base + extra.filter { id -> base.none { it.id == id } }.map { PlanItem(it, 3) }
}
fun defaultPlanItem(p: Profile, id: String, sets: Int? = null, catalog: Map<String, Exercise> = EX): PlanItem {
    val e = catalog.getValue(id)
    return PlanItem(id, sets ?: 3, e.reps, if (e.base > 0) p.bests[id]?.takeIf { it != 0.0 } ?: e.base else 0.0)
}
fun pItemWeight(item: PlanItem, catalog: Map<String, Exercise> = EX): Double = item.w ?: catalog.getValue(item.id).base.coerceAtLeast(0.0)
fun planItemTags(item: PlanItem, catalog: Map<String, Exercise> = EX): List<String> {
    val e = catalog.getValue(item.id)
    return listOf("${item.sets} x ${item.reps ?: e.reps}" + if (e.hold) " s" else "", if (e.base > 0) "${number(pItemWeight(item, catalog))} kg" else "bodyweight")
}
fun seedPlansIfNeeded(p: Profile, seedPlanId: String, catalog: Map<String, Exercise> = EX): Profile {
    if (p.plans.isNotEmpty()) {
        return p
    }
    val src = p.plan ?: TEMPLATE
    return p.copy(plans = listOf(Plan(name = src.name, id = seedPlanId, items = src.items.map { defaultPlanItem(p, it.id, it.sets, catalog) })))
}
fun assignPlanDay(p: Profile, day: Int, planId: String?): Profile = p.copy(week = if (planId.isNullOrEmpty()) p.week - day.toString() else p.week + (day.toString() to planId))
fun savePlan(p: Profile, plan: Plan, day: Int, seedPlanId: String, name: String? = null): Profile {
    if (plan.items.isEmpty()) {
        return p
    }
    val saved = plan.copy(id = plan.id ?: seedPlanId, name = name?.trim()?.takeIf { it.isNotEmpty() } ?: plan.name.takeIf { it.isNotEmpty() } ?: "Day plan")
    val plans = if (plan.id == null) p.plans + saved else p.plans.map { if (it.id == saved.id) saved else it }
    return assignPlanDay(p.copy(plans = plans), day, saved.id)
}
fun addPlanExercise(p: Profile, plan: Plan, id: String, catalog: Map<String, Exercise> = EX): Plan = if (plan.items.any { it.id == id }) plan else plan.copy(items = plan.items + defaultPlanItem(p, id, 3, catalog))
fun removePlanExercise(plan: Plan, index: Int): Plan = plan.copy(items = plan.items.filterIndexed { i, _ -> i != index })
fun stepPlanTarget(p: Profile, item: PlanItem, key: String, delta: Int, catalog: Map<String, Exercise> = EX): PlanItem {
    val e = catalog.getValue(item.id)
    return when (key) {
        "sets" -> item.copy(sets = (item.sets + delta).coerceIn(1, 8))
        "reps" -> item.copy(reps = if (e.hold) ((item.reps ?: e.reps) + delta * 5).coerceIn(5, 300) else ((item.reps ?: e.reps) + delta).coerceIn(1, 30))
        "w" -> item.copy(w = fixedOne((item.w ?: p.bests[item.id] ?: 0.0) + delta * 2.5).coerceIn(0.0, 500.0))
        else -> item
    }
}
fun addTodayExercise(p: Profile, id: String, today: LocalDate, catalog: Map<String, Exercise> = EX): Profile {
    if (planFor(p, today, catalog).any { it.id == id }) {
        return p
    }
    val current = todayOf(p, today)
    return p.copy(today = if (id in current.extra) current else current.copy(extra = current.extra + id))
}
fun wkItemMins(item: PlanItem, catalog: Map<String, Exercise> = EX): Int = (item.setsToday ?: item.sets) * (if (catalog.getValue(item.id).hold) 2 else 3) + 2
fun previewFullMins(plan: List<PlanItem>, catalog: Map<String, Exercise> = EX): Int = plan.sumOf { wkItemMins(it.copy(setsToday = it.sets), catalog) }
fun previewAlloc(plan: List<PlanItem>, budget: Int, catalog: Map<String, Exercise> = EX): List<PlanItem> {
    var run = 0
    val rows = plan.mapIndexed { index, item ->
        val row = PlanItem(item.id, item.sets, item.reps, item.w, item.sets, kept = true, cut = false)
        val mins = wkItemMins(row, catalog)
        if (index < 2 || run + mins <= budget) {
            run += mins
            row
        } else {
            row.copy(kept = false, cut = true)
        }
    }.toMutableList()
    run = rows.filter { it.kept == true }.sumOf { wkItemMins(it, catalog) }
    while (run > budget) {
        val index = rows.indices.filter { rows[it].kept == true && rows[it].setsToday!! > 2 }.maxWithOrNull(compareBy<Int> { rows[it].setsToday }.thenBy { it }) ?: break
        rows[index] = rows[index].copy(setsToday = rows[index].setsToday!! - 1)
        run = rows.filter { it.kept == true }.sumOf { wkItemMins(it, catalog) }
    }
    return rows.toList()
}
data class PreviewRows(val plan: List<PlanItem>, val full: Int, val budget: Int, val rows: List<PlanItem>)
fun previewRows(p: Profile, today: LocalDate, mins: Int? = null, catalog: Map<String, Exercise> = EX): PreviewRows {
    val plan = planFor(p, today, catalog)
    val full = previewFullMins(plan, catalog)
    return PreviewRows(plan, full, mins ?: full, previewAlloc(plan, mins ?: full, catalog))
}
fun previewKeptItems(rows: List<PlanItem>): List<PlanItem> = rows.filter { it.kept == true }.map { PlanItem(it.id, it.setsToday ?: it.sets, it.reps, it.w) }
fun previewWeight(p: Profile, item: PlanItem, today: LocalDate, catalog: Map<String, Exercise> = EX): Double {
    val e = catalog.getValue(item.id)
    if (e.base <= 0) {
        return 0.0
    }
    val w = (item.w ?: p.bests[item.id] ?: e.base) + (p.nextBump?.get(item.id) ?: 0.0)
    return if (isQuietDay(p, today)) Math.round(w * 0.9 / 2.5) * 2.5 else w
}
fun previewReps(p: Profile, item: PlanItem, catalog: Map<String, Exercise> = EX): Int = item.reps ?: catalog.getValue(item.id).reps
fun blockSetsFor(p: Profile, item: PlanItem, today: LocalDate, catalog: Map<String, Exercise> = EX): List<WorkoutSet> = List(item.sets) { WorkoutSet(w = previewWeight(p, item, today, catalog), r = previewReps(p, item, catalog)) }
fun targetLine(id: String, sets: Int, p: Profile, today: LocalDate, item: PlanItem? = null, catalog: Map<String, Exercise> = EX): String {
    val e = catalog.getValue(id)
    val it = item ?: PlanItem(id)
    val reps = previewReps(p, it, catalog)
    return if (e.hold) "$sets x $reps s hold" else if (e.base > 0) "$sets x $reps at ${number(previewWeight(p, it, today, catalog))} kg" else "$sets x $reps"
}
fun planLine(id: String, sets: Int, p: Profile, today: LocalDate, item: PlanItem? = null, catalog: Map<String, Exercise> = EX): String = "Plan ${targetLine(id, sets, p, today, item, catalog)}"

data class PlanPickerChoice(val exercise: Exercise, val added: Boolean)

fun planPickerChoices(
    plan: Plan,
    filter: String = "All",
    query: String = "",
    custom: List<Exercise> = emptyList(),
): List<PlanPickerChoice> {
    val q = query.trim().lowercase()
    val ids = plan.items.map { it.id }.toSet()
    return exerciseCatalog(custom)
        .filter { (filter == "All" || it.muscle == filter) && (q.isEmpty() || q in it.name.lowercase()) }
        .map { PlanPickerChoice(it, it.id in ids) }
}
