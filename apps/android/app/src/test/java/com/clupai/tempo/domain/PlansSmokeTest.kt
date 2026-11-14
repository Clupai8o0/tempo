package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import org.junit.Assert.*
import org.junit.Test

class PlansSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)

    @Test fun `friday shows new plan`() {
        val original = Profile()
        val plan = Plan(name = "Day plan", items = listOf(PlanItem("pushup", 4), PlanItem("curl")))
        val saved = savePlan(original, plan, 5, "pl-test")
        assertEquals("pl-test", saved.week["5"])
        assertEquals(4, saved.plans.single().items.first().sets)
        assertTrue(original.plans.isEmpty())
        assertEquals("Fri", weekPlanSummary(saved))
    }

    @Test fun `seated press in plan`() {
        assertTrue(starterPlan("Get stronger", listOf("Seated setup")).items.any { it.id == "press" })
    }

    @Test fun `no equipment plan skips pull-ups`() {
        assertTrue(starterPlan("Get stronger", listOf("No equipment")).items.all { EX.getValue(it.id).equip == "Bodyweight" && it.id != "pullup" })
    }

    @Test fun `yesterday's extra is gone`() {
        val p = Profile(plan = Plan(items = listOf(PlanItem("squat"))), today = Today("2026-11-13", extra = listOf("plank")))
        assertEquals(listOf("squat"), planFor(p, today).map { it.id })
    }

    @Test fun `today's extra is in`() {
        val p = Profile(plan = Plan(items = listOf(PlanItem("squat"))), today = Today(today.toString(), extra = listOf("plank")))
        assertEquals(listOf("squat", "plank"), planFor(p, today).map { it.id })
    }

    @Test fun `time chip strikes rows`() {
        val rows = previewAlloc(listOf(PlanItem("squat"), PlanItem("bench"), PlanItem("row")), 19)
        assertEquals(listOf(3, 2), rows.filter { it.kept == true }.map { it.setsToday })
        assertEquals(true, rows.last().cut)
        assertEquals(listOf(3, 2), previewKeptItems(rows).map { it.sets })
    }

    @Test fun `quiet day no pr`() {
        val p = Profile(bests = mapOf("squat" to 100.0), today = Today(today.toString(), easy = true))
        val item = PlanItem("squat", 1, reps = 7, w = 80.0)
        assertEquals(72.5, previewWeight(p, item, today), 0.0)
        assertEquals(listOf(WorkoutSet(w = 72.5, r = 7)), blockSetsFor(p, item, today))
        assertEquals("1 x 7 at 72.5 kg", targetLine("squat", 1, p, today, item))
        assertEquals(listOf("1 x 7", "80 kg"), planItemTags(item))
    }

    @Test fun `planned rest shows Rest day`() {
        val p = Profile(week = mapOf("5" to "pl-test"))
        assertTrue(assignPlanDay(p, 5, null).week.isEmpty())
        assertEquals("pl-test", p.week["5"])
        assertEquals(8, stepPlanTarget(p, PlanItem("squat", 8), "sets", 1).sets)
        assertEquals(300, stepPlanTarget(p, PlanItem("plank", reps = 300), "reps", 1).reps)
        assertEquals(0.0, stepPlanTarget(p, PlanItem("squat", w = 0.0), "w", -1).w!!, 0.0)
    }
}
