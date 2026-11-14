package com.clupai.tempo.domain

import com.clupai.tempo.data.AppState
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WorkoutOwnerTest {
    private val today = LocalDate.of(2026, 11, 14)
    private val people = demoProfiles(today)
    private val a = people[0].id
    private val b = people[1].id

    @Test fun `a saved workout only resumes for the person who started it`() {
        val started = startWorkout(AppState(profiles = people, current = a), today, 0L)
        assertTrue(hasOwnWorkout(started))
        assertFalse(hasOwnWorkout(started.copy(current = b)))
    }

    @Test fun `starting a workout drops someone else's and restores their profile`() {
        val s0 = startWorkout(AppState(profiles = people, current = a), today, 0L)
        // A ticks the first set; the live record changes A's profile before the app is closed.
        val ticked = completeSet(s0, 0, 0, today).state
        val bStarts = startWorkout(ticked.copy(current = b), today, 1L)
        assertEquals(b, workoutOwner(bStarts.workout)?.id)
        assertEquals(people[0], bStarts.profiles.first { it.id == a })
    }

    @Test fun `no workout means nothing to resume`() {
        val s = AppState(profiles = people, current = a)
        assertFalse(hasOwnWorkout(s))
        assertNull(workoutOwner(s.workout))
    }
}
