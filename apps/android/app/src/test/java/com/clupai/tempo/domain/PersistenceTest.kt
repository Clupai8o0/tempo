package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

class PersistenceTest {
    private val today = LocalDate.of(2026, 11, 14)

    @Test fun `fresh state has prototype version settings and no profiles`() {
        val s = freshState()
        assertEquals(3, s.v)
        assertNull(s.owner)
        assertNull(s.current)
        assertFalse(s.calm)
        assertTrue(s.haptics)
        assertTrue(s.profiles.isEmpty())
        assertEquals("sunset", s.themeId())
        assertNull(s.me())
    }

    @Test fun `current profile supplies theme and unknown current falls back`() {
        val s = AppState(current = "sam", profiles = listOf(Profile(id = "sam", theme = "aurora")))
        assertEquals("aurora", s.themeId())
        assertEquals("sunset", s.copy(current = "unknown").themeId())
    }

    @Test fun `partial legacy history gets its goal before settings change`() {
        val s = decodeState("""{"current":"p","profiles":[{"id":"p","weekGoal":2,"history":[{"date":"2026-11-01","goal":null}]}]}""")
        val hydrated = prepareState(s, today)
        assertEquals("p", hydrated.owner)
        assertEquals(2, hydrated.me()!!.history.single().goal)
        val changed = setWeekGoal(hydrated.me()!!, 5, today)
        assertEquals(2, changed.history.single().goal)
    }

    @Test fun `saved Mobility goal label becomes Consistency and others stay`() {
        val s = AppState(profiles = listOf(Profile(id = "a", goal = "Mobility"), Profile(id = "b", goal = "Strength")))
        val hydrated = prepareState(s, today)
        assertEquals(listOf("Consistency", "Strength"), hydrated.profiles.map { it.goal })
        assertEquals("Consistency", GOAL_SHORT["Get back into it"])
    }

    @Test fun `custom exercise defaults load for every profile without replacing saved bests`() {
        val ex = Exercise("c-row", "Own row", "Back", "Dumbbell", base = 20.0, custom = true)
        val state = AppState(profiles = listOf(Profile(id = "a"), Profile(id = "b", bests = mapOf(ex.id to 35.0))), custom = listOf(ex))
        val loaded = prepareState(state, today)
        assertEquals(20.0, loaded.profiles[0].bests[ex.id]!!, 0.0)
        assertEquals(35.0, loaded.profiles[1].bests[ex.id]!!, 0.0)
        assertTrue(state.profiles[0].bests.isEmpty())
    }

    @Test fun `summary and hold survive serialization together with custom targets`() {
        val p = Profile(id = "p", bests = EX.mapValues { it.value.base })
        var state = startWorkout(AppState(current = "p", profiles = listOf(p)), today, 10L, listOf(PlanItem("plank", 1)))
        state = startHoldCountdown(state, 0, 0, 20L)
        assertEquals(state, decodeState(encodeState(state)))
        state = advanceHold(state, today, 45_020L).state
        state = finishWorkout(state, today, 60_010L, 10)
        assertEquals(state, decodeState(encodeState(state)))
        assertEquals(state.summary, prepareState(decodeState(encodeState(state)), today).summary)
    }

    @Test fun `imported custom collisions keep built ins and first custom definition`() {
        val duplicate = EX.getValue("squat").copy(base = 0.0, custom = true)
        val first = Exercise("own", "Own row", "Back", "Cable", base = 20.0, custom = true)
        val catalog = exerciseMap(listOf(duplicate, first, first.copy(base = 100.0)))
        assertEquals(EX.getValue("squat"), catalog.getValue("squat"))
        assertEquals(first, catalog.getValue("own"))
    }
}
