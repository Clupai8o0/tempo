package com.clupai.tempo

import com.clupai.tempo.data.*
import com.clupai.tempo.domain.*
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class WorkoutSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)
    private val now = 1_800_000_000_000L

    private fun state(): AppState = AppState(
        current = "sam",
        owner = "sam",
        profiles = listOf(Profile(id = "sam", name = "Sam", bests = EX.mapValues { it.value.base })),
    )

    private fun start(items: List<PlanItem> = listOf(PlanItem("squat", 3), PlanItem("pushup", 3))): AppState =
        startWorkout(state(), today, now, items)

    @Test fun `smoke-w start builds kept blocks only`() {
        val rows = previewAlloc(TEMPLATE.items, 20)
        val s = start(previewKeptItems(rows))
        assertEquals(rows.count { it.kept == true }, s.workout!!.blocks.size)
    }

    @Test fun `smoke-w swap no done sets replaces`() {
        val s = applyWkSwap(start(), 0, "rdl", today)
        assertEquals(listOf("rdl", "pushup"), s.workout!!.blocks.map { it.id })
        assertEquals(3, s.workout.blocks[0].sets.size)
    }

    @Test fun `smoke-w swap after one done splits`() {
        val ticked = completeSet(start(), 0, 0, today).state
        val s = applyWkSwap(ticked, 0, "rdl", today)
        assertEquals(listOf("squat", "rdl", "pushup"), s.workout!!.blocks.map { it.id })
        assertTrue(s.workout.blocks[0].sets.single().done)
        assertEquals(2, s.workout.blocks[1].sets.size)
    }

    @Test fun `smoke-w add exercise plank`() {
        val s = addWorkoutExercise(start(), "plank", today)
        assertEquals("plank", s.workout!!.blocks.last().id)
        assertEquals(3, s.workout.blocks.last().sets.size)
    }

    @Test fun `smoke-w plank hold done r greater than or equal to 1`() {
        val s = start(listOf(PlanItem("plank", 1)))
        val held = startHoldCountdown(s, 0, 0, now)
        val result = stopHoldEarly(held, 0, 0, today, now + 1300)
        assertTrue(result.state.workout!!.blocks[0].sets[0].done)
        assertEquals(1, result.state.workout.blocks[0].sets[0].r)
        assertNull(result.state.workout.hold)
    }

    @Test fun `smoke-w feel easy next time`() {
        val s = completeSet(start(), 0, 0, today).state
        val finished = finishWorkout(s, today, now + 60_000, 10)
        assertEquals("2.5 kg more on back squat.", nextTimeCopy("Easy", finished.summary!!.workoutSnap))
    }

    @Test fun `smoke-w summary-done next bump`() {
        val s = completeSet(start(), 0, 0, today).state
        val finished = finishWorkout(s, today, now + 60_000, 10)
        val saved = completeSummary(setSummaryFeel(finished, "Easy"), today)
        assertEquals(mapOf("squat" to 2.5), saved.me()!!.nextBump)
        assertEquals("Easy", saved.me()!!.history.last().feel)
        assertEquals(today.toString(), saved.me()!!.nextHint!!.date)
        assertNull(saved.summary)
    }

    @Test fun `smoke-w quiet day no pr`() {
        val base = state()
        val p = base.me()!!.copy(today = Today(today.toString(), easy = true))
        val started = startWorkout(base.copy(profiles = listOf(p)), today, now, listOf(PlanItem("squat", 1)))
        val changed = setWorkoutValue(started, 0, 0, "w", "100")
        val result = completeSet(changed, 0, 0, today)
        assertTrue(result.state.workout!!.quiet)
        assertEquals(60.0, result.state.me()!!.bests["squat"]!!, 0.0)
        assertTrue(result.newPrs.isEmpty())
    }

    @Test fun `smoke-test done set locked`() {
        val s = completeSet(start(), 0, 0, today).state
        assertEquals(s, adjustWorkoutValue(s, 0, 0, "w", 1))
        assertEquals(s, setWorkoutValue(s, 0, 0, "w", "200"))
    }

    @Test fun `smoke-test typed weight rounds to 0 point 5`() {
        val s = setWorkoutValue(start(), 0, 0, "w", "70.3")
        assertEquals(70.5, s.workout!!.blocks[0].sets[0].w, 0.0)
    }

    @Test fun `smoke-test typed weight is a new best`() {
        val s = completeSet(setWorkoutValue(start(), 0, 0, "w", "70.3"), 0, 0, today)
        assertEquals(70.5, s.state.me()!!.bests["squat"]!!, 0.0)
        assertEquals(1, s.newPrs.size)
    }

    @Test fun `smoke-test untick undoes the set and the best`() {
        val initial = start()
        val s = completeSet(setWorkoutValue(initial, 0, 0, "w", "70.3"), 0, 0, today).state
        val undone = completeSet(s, 0, 0, today)
        assertEquals(initial.me(), undone.state.me())
        assertFalse(undone.state.workout!!.blocks[0].sets[0].done)
        assertTrue(undone.undone)
        assertNull(undone.restSeconds)
    }

    @Test fun `smoke-test leaving rolls back bests and sets`() {
        val initial = start()
        val s = completeSet(setWorkoutValue(initial, 0, 0, "w", "70.3"), 0, 0, today).state
        val left = leaveWorkout(s)
        assertEquals(initial.me(), left.me())
        assertNull(left.workout)
    }

    @Test fun `smoke-test bodyweight session hero is reps`() {
        val s = completeSet(start(listOf(PlanItem("pushup", 1))), 0, 0, today).state
        val summary = finishWorkout(s, today, now + 1, 10).summary!!
        assertFalse(summary.heroIsVolume)
        assertEquals(10.0, summary.heroNum, 0.0)
        assertEquals("reps this session", summary.heroUnit)
    }

    @Test fun `smoke-test summary hero is the real number`() {
        val s = completeSet(setWorkoutValue(start(), 0, 0, "w", "70"), 0, 0, today).state
        val summary = finishWorkout(s, today, now + 1, 10).summary!!
        assertEquals(70.0, summary.heroNum, 0.0)
        assertEquals("kg back squat, your best", summary.heroUnit)
        assertEquals("Up 10 kg on your last best", summary.heroNote)
    }

    @Test fun `smoke-test goal plus one day`() {
        val s = completeSet(start(), 0, 0, today).state
        val first = finishWorkout(s, today, now + 60_000, 10)
        val second = finishWorkout(completeSet(startWorkout(first, today, now), 0, 0, today).state, today, now + 60_000, 11)
        assertEquals(1, trainedThisWeek(second.me()!!, today))
        assertEquals(2, second.me()!!.history.size)
    }

    @Test fun `smoke-r rest shows after a set`() {
        val result = completeSet(start(), 0, 0, today)
        assertEquals(60, result.restSeconds)
        assertEquals(SetLocation(0, 1), result.nextSet)
    }

    @Test fun `smoke-r finish with open sets asks first`() {
        val s = completeSet(start(), 0, 0, today).state
        val progress = workoutProgress(s.workout!!)
        assertEquals("Finish with 1 of 6 sets?", progress.confirmTitle)
        assertEquals("The 5 open sets won't be saved.", progress.confirmMessage)
        assertTrue(progress.needsConfirmation)
    }

    @Test fun `smoke-r finish now ends it`() {
        val s = completeSet(start(), 0, 0, today).state
        val finished = finishWorkout(s, today, now + 90_000, 10)
        assertNull(finished.workout)
        assertNotNull(finished.summary)
        assertEquals(2, finished.summary!!.mins)
        assertEquals(1, finished.me()!!.history.single().sets)
    }

    @Test fun `smoke-r out-of-order ticks count one record`() {
        var s = start(listOf(PlanItem("squat", 2)))
        s = setWorkoutValue(s, 0, 0, "w", "100")
        s = setWorkoutValue(s, 0, 1, "w", "110")
        s = completeSet(s, 0, 1, today).state
        s = completeSet(s, 0, 0, today).state
        val finished = finishWorkout(s, today, now + 60_000, 10)
        assertEquals(1, finished.me()!!.totalPrs)
        assertEquals(1, finished.me()!!.history.single().prBy!!["squat"])
        assertEquals(listOf(110.0, 100.0), finished.me()!!.history.single().lifts!!["squat"]!!.map { it.w })
    }

    @Test fun `smoke-r out-of-order sets keep one record after a fix`() {
        var s = start(listOf(PlanItem("squat", 2)))
        s = setWorkoutValue(setWorkoutValue(s, 0, 0, "w", "100"), 0, 1, "w", "110")
        s = completeSet(completeSet(s, 0, 1, today).state, 0, 0, today).state
        val p = finishWorkout(s, today, now + 60_000, 10).me()!!
        val fixed = fixSet(p, "squat", 0, 1, LiftSet(100.0, 6), today)
        assertEquals(1, fixed.totalPrs)
        assertEquals(1, fixed.history.single().prBy!!["squat"])
    }

    @Test fun `workout survives JSON restart with undo snapshot`() {
        val s = completeSet(setWorkoutValue(start(), 0, 0, "w", "70"), 0, 0, today).state
        val decoded = decodeState(encodeState(s))
        assertEquals(s, decoded)
        assertEquals(state().me(), leaveWorkout(decoded).me())
    }

    @Test fun `hold countdown completes at target without a timer`() {
        val s = startHoldCountdown(start(listOf(PlanItem("plank", 1))), 0, 0, now)
        val partial = advanceHold(s, today, now + 1000).state
        assertEquals(44, partial.workout!!.hold!!.left)
        val finished = advanceHold(partial, today, now + 45_000).state
        assertEquals(45, finished.workout!!.blocks[0].sets[0].r)
        assertTrue(finished.workout.blocks[0].sets[0].done)
        assertNull(finished.workout.hold)
    }

    @Test fun `tick after midnight lands in current day`() {
        val s = completeSet(start(), 0, 0, today).state
        val later = completeSet(s, 0, 1, today.plusDays(1)).state
        assertEquals(1, later.me()!!.today!!.sets)
        val undone = completeSet(later, 0, 0, today.plusDays(1)).state
        assertEquals(1, undone.me()!!.today!!.sets)
        assertEquals(1, undone.me()!!.totalSets)
    }

    @Test fun `workout add lists fitting kit then other kit without hiding choices`() {
        val initial = start(listOf(PlanItem("pushup", 1)))
        val state = initial.copy(profiles = listOf(initial.me()!!.copy(kit = listOf("No equipment"))))
        val choices = workoutAddChoices(state, "")
        assertEquals(listOf("plank"), choices.fit.map { it.id })
        assertTrue(choices.other.any { it.id == "squat" })
        assertFalse((choices.fit + choices.other).any { it.id == "pushup" })
        assertEquals(listOf("deadlift", "rdl"), workoutAddChoices(state, " DEAD ").other.map { it.id })
    }

    @Test fun `planner picker lists all kit and marks already added moves`() {
        val choices = planPickerChoices(Plan(items = listOf(PlanItem("squat", 3))), query = "squat")
        assertTrue(choices.single().added)
        assertEquals("squat", choices.single().exercise.id)
    }
}
