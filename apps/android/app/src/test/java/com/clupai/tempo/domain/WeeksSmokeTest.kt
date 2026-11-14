package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.util.Locale
import org.junit.Assert.*
import org.junit.Test

class WeeksSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)
    @Test fun `goal plus one day`() {
        val p = Profile(history = listOf(Session("2026-11-09"), Session("2026-11-09"), Session("2026-11-15"), Session("2026-11-16"), Session("2026-11-01")))
        assertEquals("2026-11-09", weekStart(today.toString()))
        assertEquals(2, trainedThisWeek(p, today))
        assertEquals(2, weeksTrained(p, today))
        assertEquals(6, isoWeekday(today.toString()))
    }
    @Test fun `week goal refreshes behind sheet`() {
        val p = Profile(weekGoal = 5, history = listOf(Session("2026-11-02", goal = 2), Session("2026-11-03", goal = 2)))
        assertEquals(2, goalForWeek(p, "2026-11-02", today))
        assertTrue(weekGoalMetEver(p, today))
        assertEquals(5, goalForWeek(p, "2026-11-09", today))
    }
    @Test fun `week has 7 day rows`() {
        assertEquals("30 November to 6 December", weekRangeSub(LocalDate.of(2026, 12, 1), Locale.UK))
        assertEquals("9 to 15 November", weekRangeSub(today, Locale.UK))
        val p = Profile(week = mapOf("1" to "missing"))
        assertTrue(todayWeekRest(p, today))
        assertNull(planFromWeekToday(p, today))
        assertEquals(TEMPLATE, sessionPlan(p, today))
    }

    @Test fun `week has 7 day rows with localized dates`() {
        assertEquals("November 14", formatDayMonth("2026-11-14", Locale.US))
        assertEquals("Nov 14", formatDayMonth("2026-11-14", Locale.US, short = true))
        assertEquals("14 November", formatDayMonth("2026-11-14", Locale.UK))
        assertEquals("14 Nov", formatDayMonth("2026-11-14", Locale.UK, short = true))
        assertEquals("14. November", formatDayMonth("2026-11-14", Locale.GERMANY))
        assertEquals("November 30 to December 6", weekRangeSub(LocalDate.of(2026, 12, 1), Locale.US))
        assertEquals("30 November to 6 December", weekRangeSub(LocalDate.of(2026, 12, 1), Locale.UK))
    }
    @Test fun `localized day month keeps East Asian month and day suffixes`() {
        for (short in listOf(false, true)) {
            assertEquals("11月14日", formatDayMonth("2026-11-14", Locale.JAPAN, short))
            assertEquals("11月14日", formatDayMonth("2026-11-14", Locale.SIMPLIFIED_CHINESE, short))
            assertEquals("11월 14일", formatDayMonth("2026-11-14", Locale.KOREA, short))
        }
    }

}
