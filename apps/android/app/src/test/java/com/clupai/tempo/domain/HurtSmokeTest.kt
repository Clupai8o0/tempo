package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import org.junit.Assert.*
import org.junit.Test

class HurtSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)
    @Test fun `knee plan has no squat or rdl`() {
        val p = Profile(hurt = Hurt("Knee", "2026-11-14"), plan = Plan(items = listOf(PlanItem("squat", 1), PlanItem("rdl", 3))))
        val adjusted = planFor(p, today)
        assertTrue(adjusted.isNotEmpty())
        assertFalse(adjusted.any { it.id in listOf("squat", "rdl") })
        assertTrue(isQuietDay(p, today))
        assertFalse(hurtActive(p, today.plusDays(1)))
    }
    @Test fun `hurt swap keeps one set`() {
        // smoke-r chooses a loaded exercise that has an available safe swap.
        val p = Profile(hurt = Hurt("Elbow", "2026-11-14"), plan = Plan(items = listOf(PlanItem("curl", 1))))
        val adjusted = planFor(p, today)
        assertEquals(1, adjusted.first().sets)
        assertNotEquals("curl", adjusted.first().id)
    }
    @Test fun `easy makes quiet day`() {
        assertTrue(isQuietDay(Profile(today = Today(today.toString(), easy = true)), today))
        assertFalse(isQuietDay(Profile(today = Today("2026-11-13", easy = true)), today))
    }
    @Test fun `break goal line`() {
        val p = Profile(today = Today("2026-11-13", easy = true), brk = Break("2026-11-14"))
        assertFalse(isQuietDay(p, today))
        assertTrue(onBreak(p, today))
        assertEquals(Today("2026-11-14"), todayOf(p, today))
        assertEquals("2026-11-15", hurtUntilFromLen("week", today))
        assertEquals("2026-11-28", hurtUntilFromLen("2w", today))
    }

    @Test fun `easy day on in you`() {
        val p = Profile(today = Today("2026-11-13", sets = 5, easy = true))
        val easy = toggleEasyDay(p, today)
        assertTrue(todayOf(easy, today).easy)
        assertEquals(0, todayOf(easy, today).sets)
        assertFalse(todayOf(toggleEasyDay(easy, today), today).easy)
        assertTrue(todayOf(setEasyDay(p, today, true), today).easy)
        assertEquals("2026-11-13", p.today!!.date)
    }

    @Test fun `hurt removes squat from plan`() {
        val p = Profile(plan = Plan(items = listOf(PlanItem("squat"))))
        val hurt = applyHurt(p, "Knee", "week", today)
        assertFalse(planFor(hurt, today).any { it.id == "squat" })
        assertNull(clearHurt(hurt).hurt)
        assertNull(p.hurt)
    }

    @Test fun `break card visible`() {
        val p = Profile()
        val paused = takeBreak(p, 14, today)
        assertTrue(onBreak(paused, today))
        assertEquals("2026-11-28", paused.brk!!.until)
        assertNull(p.brk)
    }

    @Test fun `end break restores today card`() {
        val p = takeBreak(Profile(), 7, today)
        assertFalse(onBreak(endBreak(p), today))
        assertNull(endBreak(p).brk)
    }
}
