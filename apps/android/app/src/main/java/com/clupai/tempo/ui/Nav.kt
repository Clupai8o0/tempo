package com.clupai.tempo.ui

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** Every screen in the prototype's `SCREENS` and `render*` functions. Tabs live inside [Screen.Tabs]. */
sealed interface Screen {
    data object Welcome : Screen
    data class Onboarding(val step: Int = 0) : Screen
    data object Who : Screen
    data class Pin(val profileId: String) : Screen
    data object Tabs : Screen
    data object Preview : Screen
    data object Workout : Screen
    data object Summary : Screen
    data class Lift(val exerciseId: String) : Screen
    data object Week : Screen
    data class DayEdit(val day: Int) : Screen
    data object Adjusted : Screen
}

enum class Tab { Home, Library, Progress, You }

/** Which way a screen change slides, as the prototype's `go(screen, kind)`. */
enum class NavKind { Forward, Back, Fade }

/**
 * A back stack that mirrors the prototype's `go()` and `SCREEN_BACK`: phone Back closes the open sheet first,
 * then pops one screen. [Screen.Workout] asks before leaving (its screen handles Back itself).
 */
@Stable
class Nav(start: Screen) {
    val stack = mutableStateListOf(start)
    var tab by mutableStateOf(Tab.Home)
    var kind by mutableStateOf(NavKind.Fade)
        private set

    val current: Screen get() = stack.last()

    fun go(screen: Screen, how: NavKind = NavKind.Forward) {
        kind = how
        stack.add(screen)
    }

    /** Swaps the top screen, e.g. Workout for Summary, so Back never lands on a finished workout. */
    fun replace(screen: Screen, how: NavKind = NavKind.Forward) {
        kind = how
        stack[stack.lastIndex] = screen
    }

    /**
     * Back for a screen whose data has gone (no workout, no summary). Only acts while that screen is on top:
     * during a transition the outgoing screen is still composed and must not pop the incoming one.
     */
    fun leave(screen: Screen) {
        if (current == screen) {
            back()
        }
    }

    /** Replaces the whole stack, e.g. after onboarding or picking a profile. */
    fun reset(screen: Screen, how: NavKind = NavKind.Fade) {
        kind = how
        stack.clear()
        stack.add(screen)
    }

    /** Returns false when there is nothing to pop, so the system can close the app. */
    fun back(): Boolean {
        if (stack.size <= 1) {
            return false
        }
        kind = NavKind.Back
        stack.removeAt(stack.lastIndex)
        return true
    }
}
