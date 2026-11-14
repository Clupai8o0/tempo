package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.util.Locale

fun kitOf(p: Profile?): List<String> = p?.kit?.takeIf { it.isNotEmpty() } ?: listOf("Full gym")
fun todayOf(p: Profile, today: LocalDate): Today = p.today?.takeIf { it.date == today.toString() } ?: Today(today.toString())
fun hurtActive(p: Profile?, today: LocalDate): Boolean = p?.hurt?.let { it.until >= today.toString() } ?: false
fun onBreak(p: Profile?, today: LocalDate): Boolean = p?.brk?.let { it.until >= today.toString() } ?: false
fun isQuietDay(p: Profile?, today: LocalDate): Boolean = hurtActive(p, today) || (p?.today?.let { it.date == today.toString() && it.easy } ?: false)
fun areaLoads(id: String, area: String): Boolean = AREA_LOADS[area]?.contains(id) ?: false
fun swapsFor(id: String, p: Profile, exclude: List<String> = emptyList(), catalog: Map<String, Exercise> = EX): List<Exercise> {
    val e = catalog.getValue(id)
    val pool = catalog.values.filter { it.id != id && it.id !in exclude && kitAllows(it, kitOf(p)) }
    return pool.filter { it.muscle == e.muscle } + pool.filter { it.muscle != e.muscle && it.muscle in (NEAR_MUSCLE[e.muscle] ?: emptyList()) }
}
data class HurtChange(val from: String, val to: String?, val kind: String)
data class HurtAdjustment(val items: List<PlanItem>, val changes: List<HurtChange>)
fun hurtApplyItems(p: Profile, items: List<PlanItem>, catalog: Map<String, Exercise> = EX): HurtAdjustment {
    val area = requireNotNull(p.hurt).area
    val used = mutableListOf<String>()
    val out = mutableListOf<PlanItem>()
    val changes = items.map { item ->
        if (!areaLoads(item.id, area)) {
            out.add(item)
            HurtChange(item.id, item.id, "kept")
        } else {
            val swap = swapsFor(item.id, p, used, catalog).find { !areaLoads(it.id, area) }
            if (swap == null) {
                HurtChange(item.id, null, "removed")
            } else {
                used.add(swap.id)
                out.add(defaultPlanItem(p, swap.id, item.sets, catalog))
                HurtChange(item.id, swap.id, "swap")
            }
        }
    }
    if (out.isEmpty()) {
        out.add(defaultPlanItem(p, "plank", 3, catalog))
    }
    return HurtAdjustment(out.toList(), changes)
}
fun hurtChanges(p: Profile, today: LocalDate, catalog: Map<String, Exercise> = EX): List<HurtChange> = if (hurtActive(p, today)) hurtApplyItems(p, sessionPlan(p, today).items, catalog).changes else emptyList()
fun hurtFriendlyLine(p: Profile, locale: Locale = Locale.getDefault()): String = requireNotNull(p.hurt).let { "${it.area}-friendly until ${fmtLongDate(it.until, locale)}" }
fun hurtUntilFromLen(len: String, today: LocalDate): String = when (len) {
    "today" -> today.toString()
    "week" -> addDays(weekStart(today.toString()), 6)
    else -> today.plusDays(14).toString()
}

fun setEasyDay(p: Profile, today: LocalDate, easy: Boolean): Profile =
    p.copy(today = todayOf(p, today).copy(easy = easy))

fun toggleEasyDay(p: Profile, today: LocalDate): Profile =
    setEasyDay(p, today, !todayOf(p, today).easy)

fun applyHurt(p: Profile, area: String?, len: String, today: LocalDate): Profile {
    if (area.isNullOrEmpty()) {
        return p
    }
    return p.copy(hurt = Hurt(area, hurtUntilFromLen(len, today)))
}

fun clearHurt(p: Profile): Profile = p.copy(hurt = null)

fun takeBreak(p: Profile, days: Int, today: LocalDate): Profile =
    p.copy(brk = Break(today.plusDays(days.toLong()).toString()))

fun endBreak(p: Profile): Profile = p.copy(brk = null)
