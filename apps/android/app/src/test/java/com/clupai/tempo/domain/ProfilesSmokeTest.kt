package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import org.junit.Assert.*
import org.junit.Test

class ProfilesSmokeTest {
    @Test fun `adding someone never signs out the current person`() {
        val first = finishOnboard(AppState(), startOb().copy(name = "Maya"), 1000)
        val added = finishOnboard(first, startOb("add").copy(name = "Theo", pinValue = "1234"), 2000)
        assertEquals(first.current, added.current)
        assertEquals(first.owner, added.owner)
        assertEquals(2, added.profiles.size)
        assertEquals("1234", added.profiles.last().pin)
    }
    @Test fun `PIN protected profile reload opens picker and verifies PIN`() {
        val p = Profile(id = "p", pin = "1234")
        val state = AppState(current = "p", profiles = listOf(p))
        assertEquals("who", initialScreen(state).screen)
        assertNull(initialScreen(state).state.current)
        assertEquals("pin", pickProfile(state, "p").screen)
        assertFalse(verifyPin(state, "p", "0000").accepted)
        assertTrue(verifyPin(state, "p", "1234").accepted)
    }
    @Test fun `new exercise save validation and kit search filters`() {
        assertFalse(libNewCanSave("  ", "Back"))
        assertFalse(libNewCanSave("New move", ""))
        val state = addCustomExercise(AppState(profiles = listOf(Profile(id = "p", kit = listOf("No equipment")))), "My row", "Back", "Cable", 1000)
        val e = state.custom.single()
        assertEquals(20.0, state.profiles.single().bests[e.id]!!, 0.0)
        assertTrue(libFilteredList(state.profiles.single(), custom = state.custom, query = "MY ROW").isEmpty())
        assertEquals(listOf(e), libFilteredList(state.profiles.single(), custom = state.custom, query = " MY ROW ", kitOnly = false))
    }
    @Test fun `delete profile transfers owner and clears current profile`() {
        val state = AppState(owner = "a", current = "a", profiles = listOf(Profile(id = "a"), Profile(id = "b")))
        assertEquals("b", deleteProfile(state, "a").owner)
        assertNull(deleteProfile(state, "a").current)
        assertNull(deleteProfile(deleteProfile(state, "a"), "b").owner)
    }
    @Test fun `onboarding PIN confirmation rejects mismatch then finishes`() {
        var result = OnboardPinResult(startOb("add").copy(name = "Rae", step = 3), AppState())
        for (digit in "1234") {
            result = obPinDigit(result.state, result.draft, digit.toString(), 1000)
        }
        assertEquals("confirm", result.draft!!.pinPhase)
        for (digit in "0000") {
            result = obPinDigit(result.state, result.draft, digit.toString(), 1000)
        }
        assertTrue(result.wrongPin)
        assertTrue(result.state.profiles.isEmpty())
        for (digit in "1234") {
            result = obPinDigit(result.state, result.draft, digit.toString(), 1000)
        }
        assertNull(result.draft)
        assertEquals("1234", result.state.profiles.single().pin)
        assertNull(result.state.current)
    }
    @Test fun `only owner removes PIN and week goal updates this week`() {
        val state = AppState(owner = "a", current = "b", profiles = listOf(Profile(id = "a"), Profile(id = "b", pin = "1234")))
        assertEquals("1234", removePin(state, "b").profiles.last().pin)
        assertNull(removePin(state.copy(current = "a"), "b").profiles.last().pin)
        val today = java.time.LocalDate.of(2026, 11, 14)
        val p = Profile(history = listOf(Session("2026-11-01", goal = 3), Session("2026-11-10", goal = 3)))
        assertEquals(listOf(3, 5), setWeekGoal(p, 5, today).history.map { it.goal })
        assertFalse(obCanContinue(null, 0))
        assertFalse(obCanContinue(startOb().copy(name = "  "), 0))
        assertFalse(obCanContinue(startOb().copy(kit = emptyList()), 1))
    }

    @Test fun `onboarding back keeps name and returns through steps`() {
        val draft = startOb().copy(name = "  Maya  ", step = 2)
        val back = obHistoryBack(draft)!!
        assertEquals("  Maya  ", back.name)
        assertEquals(1, back.step)
        assertNull(obHistoryBack(back.copy(step = 0)))
    }

    @Test fun `PIN confirm back clears first PIN and allows saved confirmation`() {
        val state = AppState(current = "owner", profiles = listOf(Profile(id = "owner")))
        val draft = startOb("add").copy(name = "Theo", step = 2)
        var result = nextOnboard(state, draft, 1000)
        assertEquals(3, result.draft!!.step)
        for (digit in "9876") {
            result = obPinDigit(result.state, result.draft, digit.toString(), 1000)
        }
        result = result.copy(draft = obHistoryBack(result.draft))
        assertEquals("", result.draft!!.pinValue)
        assertEquals("enter", result.draft!!.pinPhase)
        for (digit in "12341234") {
            result = obPinDigit(result.state, result.draft, digit.toString(), 1000)
        }
        assertEquals("1234", result.state.profiles.last().pin)
        assertEquals("owner", result.state.current)
        assertNull(result.draft)
    }

    @Test fun `PIN enter back returns to preview and next restarts entry`() {
        val draft = startOb("add").copy(step = 3, pinBuf = "12")
        val back = obHistoryBack(draft)!!
        assertEquals(2, back.step)
        assertEquals("", back.pinBuf)
        assertEquals(3, nextOnboard(AppState(), back, 1000).draft!!.step)
    }

    @Test fun `kit no equipment is exclusive and empty choice falls back to full gym`() {
        val none = toggleOnboardKit(startOb().copy(kit = listOf("Full gym", "Bands")), "No equipment")
        assertEquals(listOf("No equipment"), none.kit)
        assertEquals(listOf("Full gym"), toggleOnboardKit(none, "No equipment").kit)
        assertEquals(listOf("Home dumbbells"), toggleOnboardKit(none, "Home dumbbells").kit)
        val mixed = toggleOnboardKit(startOb(), "Bands")
        assertEquals(listOf("Full gym", "Bands"), mixed.kit)
        assertEquals(listOf("Full gym"), toggleOnboardKit(startOb(), "Full gym").kit)
    }

    @Test fun `next preview finishes unlocked first profile`() {
        val result = nextOnboard(AppState(), startOb().copy(name = "Maya", step = 2), 1000)
        assertNull(result.draft)
        assertEquals(result.state.owner, result.state.current)
        assertEquals("Maya", result.state.profiles.single().name)
    }

}
