package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import org.junit.Assert.*
import org.junit.Test

class RecordsSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)
    private fun row(days: Long, vararg weights: Double, quiet: Boolean = false, prs: Int = weights.size) = Session(date = today.minusDays(days).toString(), ex = listOf("squat"), lifts = mapOf("squat" to weights.map { LiftSet(it, 5) }), prBy = mapOf("squat" to prs), prs = prs, quiet = quiet)

    @Test fun `easy day does not move the gain`() {
        val p = Profile(history = listOf(row(20, 80.0), row(10, 90.0), row(3, 120.0, quiet = true)))
        assertEquals(90.0, recomputeBest(p, "squat").bests["squat"]!!, 0.0)
        assertEquals("Best 90 x 5", historyBestLine(p, "squat"))
        assertEquals(10.0, gain12Week(p, "squat", today)!!.gain, 0.0)
        assertNull(historyBestLine(Profile(history = listOf(row(1, 120.0, quiet = true))), "squat"))
    }

    @Test fun `fixing an early set takes back a later record`() {
        val p = Profile(history = listOf(row(9, 100.0), row(5, 105.0)), totalPrs = 2)
        val fixed = fixSet(p, "squat", 0, 0, LiftSet(110.0, 5), today)
        assertEquals(100.0, p.history[0].lifts!!["squat"]!![0].w, 0.0)
        assertEquals(1, fixed.totalPrs)
        assertFalse(fixed.history[1].prBy!!.containsKey("squat"))
        assertEquals(110.0, fixed.bests["squat"]!!, 0.0)
        val below = fixSet(fixed, "squat", 0, 0, LiftSet(50.0, 5), today)
        assertFalse(below.history[0].prBy!!.containsKey("squat"))
        assertEquals(1, below.history[1].prBy!!["squat"])
    }

    @Test fun `deleting one of two record sets counts one`() {
        val p = Profile(history = listOf(row(9, 80.0), row(5, 100.0, 110.0)), totalPrs = 3)
        val fixed = fixSet(p, "squat", 1, 1, null, today)
        assertEquals(2, fixed.totalPrs)
        assertEquals(1, fixed.history[1].prs)
        assertEquals(fixed, fixSet(fixed, "squat", 1, 0, null, today))
        assertEquals(p, fixSet(p, "squat", 1, 0, LiftSet(Double.NaN, 5), today))
        assertEquals(p, fixSet(p, "squat", 1, 0, LiftSet(100.0, 0), today))
    }

    @Test fun `out-of-order sets keep one record after a fix`() {
        val p = Profile(history = listOf(row(0, 110.0, 100.0, prs = 1)), totalPrs = 1, today = Today(today.toString(), prs = 1))
        val fixed = fixSet(p, "squat", 0, 1, LiftSet(100.0, 6), today)
        assertEquals(1, fixed.totalPrs)
        assertEquals(1, fixed.today!!.prs)
        val legacy = Profile(history = listOf(row(1, 100.0).copy(prBy = null)), totalPrs = 7)
        assertEquals(legacy, recheckLiftPrs(legacy, "squat", today))
    }

    @Test fun `bodyweight session hero is reps`() {
        assertEquals("10, 8 reps", fmtSets("pushup", listOf(LiftSet(r = 10), LiftSet(r = 8))))
        assertEquals("45 s, 40 s", fmtSets("plank", listOf(LiftSet(r = 45), LiftSet(r = 40))))
        assertEquals("60 x 5, 5", fmtSets("bench", listOf(LiftSet(60.0, 5), LiftSet(60.0, 5))))
        assertEquals(18.0, sessionVolume("pushup", listOf(LiftSet(100.0, 10), LiftSet(r = 8))), 0.0)
        val w = Workout(blocks = listOf(WorkoutBlock("pushup", listOf(WorkoutSet(r = 10, done = true)))))
        assertEquals("One more rep on each set.", nextTimeCopy("Easy", w))
        assertEquals("Same weights, a little more rest.", nextTimeCopy("Hard", null))
        assertEquals(0.0, recomputeSessionFromLifts(Session(today.toString(), lifts = mapOf("pushup" to listOf(LiftSet(100.0, 10))))).volume, 0.0)
    }
    @Test fun `custom exercise records and twelve week boundaries`() {
        val custom = Exercise("custom", "Custom row", "Back", "Dumbbell", base = 10.0)
        val catalog = EX + (custom.id to custom)
        val sets = listOf(LiftSet(20.0, 5), LiftSet(22.5, 4))
        val h = Session(today.toString(), lifts = mapOf("custom" to sets))
        val p = recomputeProfileTotals(Profile(history = listOf(recomputeSessionFromLifts(h, catalog))))
        assertEquals(190.0, p.totalVolume, 0.0)
        assertEquals(2, p.totalSets)
        assertEquals(2, setsPerMuscle30(p, today, catalog)["Back"])
        assertEquals("Best 22.5 x 4", historyBestLine(p, "custom", catalog))
        assertEquals(listOf(custom), exercisesWithLifts(p, catalog))
        assertFalse(EX.containsKey("custom"))
        val start = today.minusDays((today.dayOfWeek.value - 1).toLong()).minusWeeks(11)
        val window = Profile(history = listOf(row(1, 80.0).copy(date = start.minusDays(1).toString()), row(1, 90.0).copy(date = start.toString())))
        assertEquals(1, liftRows12Weeks(window, "squat", today).size)
        assertNull(gain12Week(window, "squat", today))
        val bumped = Profile(nextBump = mapOf("squat" to 2.5, "bench" to 2.5))
        assertEquals(mapOf("bench" to 2.5), consumeNextBump(bumped, "squat").nextBump)
        assertNull(consumeNextBump(consumeNextBump(bumped, "squat"), "bench").nextBump)
    }

    @Test fun `last week receipt counts distinct days`() {
        val monday = today.minusDays((today.dayOfWeek.value - 1).toLong()).minusWeeks(1)
        val p = Profile(history = listOf(
            Session(monday.toString(), sets = 2, volume = 100.0, prs = 1),
            Session(monday.toString(), sets = 3, volume = 200.0, mins = 20),
            Session(monday.plusDays(6).toString(), sets = 1),
            Session(monday.plusDays(7).toString(), sets = 99)
        ))
        val r = lastWeekStats(p, today)
        assertEquals(2, r.days)
        assertEquals(6, r.sets)
        assertEquals(300.0, r.volume, 0.0)
        assertEquals(110, r.mins)
        assertEquals(p.history.first(), r.best)
    }
    @Test fun `fix set  warning names the real next best`() {
        val p = Profile(id = "maya", history = listOf(row(9, 100.0, 90.0), row(5, 95.0)), bests = mapOf("squat" to 100.0))
        val draft = loadFixDraft(p, "squat", 0)!!
        assertEquals("This was your best. Fixing it puts your best back to 95 x 5.", liftFixWarning(p, draft.copy(w = 80.0)))
        assertEquals("This becomes your new best.", liftFixWarning(p, draft.copy(w = 105.0)))
        assertEquals("", liftFixWarning(p, draft))
    }

    @Test fun `reopened sheet shows the saved weight`() {
        val p = Profile(id = "maya", history = listOf(row(1, 105.0, 100.0)))
        val original = loadFixDraft(p, "squat", 0)!!
        val edited = adjustFixDraft(original, "w", 1)
        assertEquals(107.5, edited.w, 0.0)
        assertEquals(edited, loadFixDraft(p, "squat", 0, edited))
        assertEquals(105.0, loadFixDraft(p, "squat", 0)!!.w, 0.0)
        assertEquals(105.0, loadFixDraft(p.copy(id = "other"), "squat", 0, edited)!!.w, 0.0)
        assertEquals(100.0, selectFixSet(p, original, 1)!!.w, 0.0)
        assertEquals(500.0, adjustFixDraft(original.copy(w = 500.0), "w", 1).w, 0.0)
        assertEquals(1, adjustFixDraft(original.copy(r = 1), "r", -1).r)
        val hold = original.copy(id = "plank", r = 5)
        assertEquals(5, adjustFixDraft(hold, "r", -1).r)
        assertEquals(10, adjustFixDraft(hold, "r", 1).r)
    }
    @Test fun `easy day is not the best (bests)`() {
        val p = Profile(history = listOf(row(9, 100.0), row(5, 105.0), row(2, 120.0, quiet = true)))
        assertEquals(105.0, recomputeBest(p, "squat").bests["squat"]!!, 0.0)
    }

    @Test fun `easy day is not the best (row line)`() {
        val p = Profile(history = listOf(row(9, 100.0), row(5, 105.0), row(2, 120.0, quiet = true)))
        assertTrue(bestLiftRowLine(p, "squat").startsWith("Best 105 x 5,"))
    }

    @Test fun `easy day is not the best (history line)`() {
        val p = Profile(history = listOf(row(9, 100.0), row(5, 105.0), row(2, 120.0, quiet = true)))
        assertEquals("Best 105 x 5", historyBestLine(p, "squat"))
    }

    @Test fun `best row is the 105 session`() {
        val p = Profile(history = listOf(row(9, 100.0), row(5, 105.0), row(2, 120.0, quiet = true)))
        assertEquals(today.minusDays(5).toString(), bestLiftRow(p, "squat")!!.date)
    }

    @Test fun `all-easy lift shows no null best`() {
        val p = Profile(history = listOf(row(2, 120.0, quiet = true)))
        assertNull(historyBestLine(p, "squat"))
        assertEquals("", bestLiftRowLine(p, "squat"))
        assertNotNull(lastLift(p, "squat"))
    }

    @Test fun `below the starting weight is no record`() {
        val p = Profile(history = listOf(row(9, 50.0), row(5, 105.0)), totalPrs = 2)
        val checked = recheckLiftPrs(p, "squat", today)
        assertFalse(checked.history[0].prBy!!.containsKey("squat"))
        assertEquals(1, checked.history[1].prBy!!["squat"])
        assertEquals(1, checked.totalPrs)
    }

    @Test fun `raising a lighter set adds a record`() {
        val p = Profile(history = listOf(row(9, 80.0), row(5, 90.0, 100.0, prs = 1)), totalPrs = 2)
        val checked = recheckLiftPrs(p, "squat", today)
        assertEquals(2, checked.history[1].prBy!!["squat"])
        assertEquals(3, checked.totalPrs)
    }

    @Test fun `draft moves the weight`() {
        val p = Profile(id = "maya", history = listOf(row(1, 105.0)))
        assertEquals(107.5, adjustFixDraft(loadFixDraft(p, "squat", 0)!!, "w", 1).w, 0.0)
        assertEquals(105.0, p.history[0].lifts!!["squat"]!![0].w, 0.0)
    }
}
