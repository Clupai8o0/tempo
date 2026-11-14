package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate
import java.util.Locale
import org.junit.Assert.*
import org.junit.Test

class CopySmokeTest {
    @Test fun `copy rounds decimal ties like JavaScript toFixed`() {
        assertEquals("2.5k", fmtK(2550.0))
        assertEquals("1.1k", fmtK(1050.0))
        assertEquals("3.0k", fmtK(3000.0))
        assertEquals(2.3, fixedOne(2.25), 0.0)
        assertEquals(2.5, fixedOne(2.55), 0.0)
    }
    @Test fun `pronouns names and formatted numbers match prototype copy`() {
        assertEquals("1.5k", fmtK(1500.0))
        assertEquals("10k", fmtK(10000.0))
        assertEquals("60", number(60.0))
        assertEquals("Rae's", pronoun(Profile(name = "Rae", pronouns = "name"), "poss"))
        assertEquals("their", pronoun(Profile(pronouns = "any"), "poss"))
        assertEquals("New here", trainingSince(Profile(), Locale.ENGLISH))
    }
    @Test fun `timed holds and quiet records show workout block hints`() {
        val p = Profile(bests = mapOf("squat" to 60.0))
        assertEquals("Records stay quiet today.", blockHint(p, Workout(quiet = true), WorkoutBlock("squat")))
        assertEquals("Timed hold, tap play to start", blockHint(p, Workout(quiet = true), WorkoutBlock("plank")))
    }
    @Test fun `first session home action and paused week goal copy`() {
        val today = LocalDate.of(2026, 11, 14)
        assertEquals("See the session", homeCopy(Profile(), today, 9).startLabel)
        assertEquals("Week goal paused", goalLine(Profile(brk = Break("2026-11-15")), "Line", today).head)
    }
    @Test fun `hero shows the user's figure, on a planned hero lift when the usual one is not planned`() {
        val today = LocalDate.of(2026, 11, 14)
        fun plan(vararg ids: String) = Plan(name = "Day", items = ids.map { PlanItem(it, 3) })
        assertEquals("squat-woman", heroExercise(Profile(identity = "woman"), today).img)
        assertEquals("squat-man", heroExercise(Profile(identity = "man"), today).img) // the starter template has no deadlift
        assertEquals("deadlift-man", heroExercise(Profile(identity = "man", plan = plan("squat", "deadlift")), today).img)
        assertEquals("kettlebell-older", heroExercise(Profile(identity = "unsaid"), today).img)
        assertEquals("deadlift-woman", heroExercise(Profile(identity = "woman", plan = plan("bench", "deadlift")), today).img)
        assertEquals("pushup-nb", heroExercise(Profile(identity = "nonbinary", plan = plan("squat", "pushup")), today).img)
        assertEquals("pushup-nb", heroExercise(Profile(identity = "nonbinary", plan = plan("bench")), today).img)
    }
    @Test fun `every hero lift is drawn for every figure`() {
        val missing = HERO_ART.values.flatMap { art -> HERO_FIGURE.values.map { "art_${art}_$it.webp" } }
            .filterNot { java.io.File("src/main/res/drawable/$it").exists() }
        assertEquals(emptyList<String>(), missing)
    }
}
