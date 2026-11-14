package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.util.Locale
import org.junit.Assert.*
import org.junit.Test

class ProgressTest {
    private val today = LocalDate.of(2026, 11, 14)

    @Test fun `weekly volume has eight Monday buckets and the first tied peak`() {
        val p = Profile(history = listOf(Session("2026-11-02", volume = 100.0), Session("2026-11-09", volume = 40.0), Session("2026-11-15", volume = 60.0)))
        val data = weeklyVolume(p, today)
        assertEquals(listOf("7w", "6w", "5w", "4w", "3w", "2w", "1w", "Now"), data.weeks.map { it.label })
        assertEquals(100.0, data.max, 0.0)
        assertEquals(6, data.peak)
        assertEquals(100.0, data.weeks.last().vol, 0.0)
        assertEquals(124.0, data.weeks.last().height, 0.0)
        assertEquals(1.0, weeklyVolume(Profile(), today).max, 0.0)
        assertEquals(-1, weeklyVolume(Profile(), today).peak)
    }

    @Test fun `training calendar aggregates dates and uses the upper session median`() {
        val p = Profile(history = listOf(Session("2026-11-09", volume = 10.0), Session("2026-11-09", volume = 20.0), Session("2026-11-10", volume = 40.0), Session("2026-11-11", volume = 100.0)))
        val data = trainingCalendar(p, today)
        assertEquals(40.0, data.liteCut, 0.0)
        assertEquals(35, data.cells.size)
        assertEquals("2026-10-12", data.cells.first().date)
        assertEquals("2026-11-15", data.cells.last().date)
        assertTrue(data.cells.last().future)
        assertTrue(data.cells.single { it.date == "2026-11-14" }.today)
        assertTrue(data.cells.single { it.date == "2026-11-09" }.lite)
        assertFalse(data.cells.single { it.date == "2026-11-10" }.lite)
    }

    @Test fun `progress statements count sessions in the inclusive thirty day window`() {
        val p = Profile(history = listOf(Session(today.minusDays(30).toString(), volume = 500.0), Session(today.minusDays(31).toString(), volume = 999.0)))
        val data = progressData(p, today, locale = Locale.US)
        assertEquals(1, data.month.sessions)
        assertEquals(500.0, data.month.volume, 0.0)
        assertEquals("1 session and 500 kg moved in the last 30 days. You trained in 1 of the last 12 weeks.", data.statement)
        assertEquals("Your first session starts this page.", progressData(Profile(), today).statement)
        assertEquals("Nothing logged yet. Finish one workout and this page starts filling in.", progressData(Profile(history = listOf(Session("2020-01-01"))), today).statement)
        assertEquals("Legs", data.lightestMuscle)
        assertEquals("", data.muscleNote)
    }

    @Test fun `muscle ratios use three decimals and the first lightest muscle`() {
        val p = Profile(history = listOf(Session(today.toString(), lifts = mapOf("squat" to List(3) { LiftSet() }, "bench" to listOf(LiftSet())))))
        val data = progressData(p, today)
        assertEquals("1.000", data.muscles.single { it.name == "Legs" }.fill)
        assertEquals("0.333", data.muscles.single { it.name == "Chest" }.fill)
        assertEquals("Back", data.lightestMuscle)
        assertEquals("Back are light this month.", data.muscleNote)
    }

    @Test fun `lift chart includes easy days and keeps a flat series on the baseline`() {
        val p = Profile(history = listOf(Session("2026-11-01", lifts = mapOf("bench" to listOf(LiftSet(60.0, 5)))), Session("2026-11-10", quiet = true, lifts = mapOf("bench" to listOf(LiftSet(70.0, 5))))))
        val chart = liftChart(p, "bench", today, locale = Locale.US)!!
        assertEquals(listOf(ChartPoint(8.0, 152.0), ChartPoint(324.0, 36.0)), chart.points)
        assertEquals("Bench press best set from 60 kg in Nov to 70 kg in Nov", chart.accessibleLabel)
        val flat = p.copy(history = p.history.map { it.copy(lifts = mapOf("plank" to listOf(LiftSet(r = 45)))) })
        assertEquals(listOf(152.0, 152.0), liftChart(flat, "plank", today)!!.points.map { it.y })
        assertNull(liftChart(Profile(), "bench", today))
    }

    @Test fun `lift detail most session includes easy days and first volume ties`() {
        val p = Profile(history = List(14) { i -> Session(today.minusDays((14 - i).toLong()).toString(), quiet = i == 0, lifts = mapOf("bench" to listOf(LiftSet(if (i == 0) 100.0 else 60.0, 5)))) })
        val detail = liftDetail(p, "bench", today)!!
        assertEquals(14, detail.sessions)
        assertEquals(12, detail.rows.size)
        assertEquals(p.history.last().date, detail.rows.first().date)
        assertEquals(500.0, detail.mostValue, 0.0)
        assertEquals(p.history.first().date, detail.most!!.date)
        assertEquals(60.0, detail.bestSet!!.w, 0.0)
    }

    @Test fun `receipt says whether the goal and new best happened`() {
        val p = Profile(history = listOf(Session("2026-11-02", sets = 4, volume = 500.0, prs = 1, mins = 65)))
        val copy = receiptCopy(p, today)
        assertEquals("Had a new best", copy.best)
        assertEquals("1 h 5 min", copy.time)
        assertEquals("1 of 3", copy.days)
        assertEquals("A short week still counts. Trained in 1 of the last 12 weeks.", copy.foot)
        assertEquals("No new bests", receiptCopy(Profile(), today).best)
    }
    @Test fun `progress gain statement takes precedence over thirty day volume`() {
        val p = Profile(history = listOf(
            Session("2026-10-01", lifts = mapOf("bench" to listOf(LiftSet(60.0, 5)))),
            Session("2026-11-01", lifts = mapOf("bench" to listOf(LiftSet(70.0, 5))))
        ))
        assertEquals("Bench press is up 10 kg since October. You trained in 2 of the last 12 weeks.", progressData(p, today, locale = Locale.US).statement)
    }

    @Test fun `most in one session keeps the first tied row and omits zero totals`() {
        val p = Profile(history = listOf(
            Session("2026-11-01", lifts = mapOf("pushup" to listOf(LiftSet(r = 10)))),
            Session("2026-11-02", lifts = mapOf("pushup" to listOf(LiftSet(r = 10))))
        ))
        assertEquals("2026-11-01", liftDetail(p, "pushup", today)!!.most!!.date)
        assertNull(liftDetail(Profile(history = listOf(Session(today.toString(), lifts = mapOf("pushup" to listOf(LiftSet()))))), "pushup", today)!!.most)
    }
}
