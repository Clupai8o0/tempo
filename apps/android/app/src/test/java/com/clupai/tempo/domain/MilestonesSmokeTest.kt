package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class MilestonesSmokeTest {
    private val today = LocalDate.of(2026, 11, 14)

    private fun met(id: String, p: Profile): Boolean = milestoneMet(MILESTONES.first { it.id == id }, p, today)

    @Test fun `first session awards only after history push`() {
        assertFalse(met("first", Profile(totalSets = 1)))
        val p = Profile(history = listOf(Session(today.toString())))
        assertTrue(met("first", p))
        val award = awardMilestones(p, today)
        assertEquals(listOf("first"), award.milestones.map { it.id })
        assertTrue(awardMilestones(award.profile, today).milestones.isEmpty())
        assertTrue(p.milestones.isEmpty())
    }

    @Test fun `first new best milestone uses actual record total`() {
        assertFalse(met("firstpr", Profile()))
        assertTrue(met("firstpr", Profile(totalPrs = 1)))
        assertEquals("Beat a personal best", milestoneLeft(MILESTONES.first { it.id == "firstpr" }, Profile()))
    }

    @Test fun `week goal hit counts distinct days and historical goals`() {
        val monday = weekStart(today.toString())
        val p = Profile(weekGoal = 2, history = listOf(Session(monday), Session(monday)))
        assertFalse(met("weekgoal", p))
        assertTrue(met("weekgoal", p.copy(history = p.history + Session(addDays(monday, 1)))))
        val lastMonday = addDays(monday, -7)
        assertTrue(met("weekgoal", Profile(weekGoal = 7, history = listOf(Session(lastMonday, goal = 1)))))
    }

    @Test fun `back at it needs a fourteen day gap between sessions`() {
        val p = Profile(history = listOf(Session(today.minusDays(14).toString()), Session(today.toString())))
        assertTrue(met("back", p))
        assertFalse(met("back", p.copy(history = listOf(Session(today.minusDays(13).toString()), Session(today.toString())))))
        assertFalse(met("back", Profile(history = listOf(Session(today.minusDays(100).toString())))))
    }

    @Test fun `ten and twenty five sessions count sessions rather than days`() {
        val p = Profile(history = List(25) { Session(today.toString()) })
        assertTrue(met("s10", p))
        assertTrue(met("s25", p))
        assertFalse(met("s25", p.copy(history = p.history.dropLast(1))))
        assertEquals("0 more sessions", milestoneLeft(MILESTONES.first { it.id == "s25" }, p))
    }

    @Test fun `ten tonne counts volume and explorer counts distinct exercises`() {
        assertFalse(met("tonne", Profile(totalVolume = 9999.5)))
        assertTrue(met("tonne", Profile(totalVolume = 10000.0)))
        val p = Profile(history = listOf(Session(today.toString(), ex = listOf("squat", "squat", "curl", "row", "press"))))
        assertFalse(met("explorer", p))
        assertTrue(met("explorer", p.copy(history = p.history + Session(today.toString(), ex = listOf("plank")))))
        assertEquals("1 more exercises", milestoneLeft(MILESTONES.first { it.id == "explorer" }, p))
    }

    @Test fun `unticking last record removes provisional milestone`() {
        val p = Profile(id = "sam", bests = EX.mapValues { it.value.base })
        val s = startWorkout(AppState(current = "sam", profiles = listOf(p)), today, 0L, listOf(PlanItem("squat", 1, w = 70.0)))
        val ticked = completeSet(s, 0, 0, today).state
        assertTrue("firstpr" in ticked.me()!!.milestones)
        val undone = completeSet(ticked, 0, 0, today).state
        assertEquals(p, undone.me())
    }
}
