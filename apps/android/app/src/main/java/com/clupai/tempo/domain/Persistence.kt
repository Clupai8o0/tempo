package com.clupai.tempo.domain

import com.clupai.tempo.data.AppState
import java.time.LocalDate

/** The prototype's startup migrations. A saved live workout and its snapshot remain intact. */
fun prepareState(state: AppState, today: LocalDate): AppState {
    val profiles = state.profiles.map { original ->
        val goal = original.weekGoal.takeUnless { it == 0 } ?: 3
        var profile = original.copy(
            goal = if (original.goal == "Mobility") "Consistency" else original.goal,
            weekGoal = goal,
            history = original.history.map { session ->
                if (session.goal == null || session.goal == 0) session.copy(goal = goal) else session
            },
            bests = state.custom.fold(original.bests) { bests, exercise ->
                if (exercise.id in bests) bests else bests + (exercise.id to exercise.base)
            },
        )
        profile = synthLifts(profile, state.custom)
        awardMilestones(profile, today).profile
    }
    return state.copy(
        owner = state.owner?.takeIf { it.isNotEmpty() } ?: profiles.firstOrNull()?.id,
        profiles = profiles,
    )
}
