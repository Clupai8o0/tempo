package com.clupai.tempo.domain

import com.clupai.tempo.data.*
import java.time.LocalDate

data class OnboardDraft(
    val mode: String = "first",
    val step: Int = 0,
    val name: String = "",
    val pronouns: String = "they/them",
    val avatar: String = "avatar-nb",
    val figures: String = "me",
    val trainGoal: String = "Get stronger",
    val kit: List<String> = listOf("Full gym"),
    val weekGoal: Int = 3,
    val theme: String = "sunset",
    val pinLock: Boolean = false,
    val pinBuf: String = "",
    val pinPhase: String = "enter",
    val pinValue: String = ""
)
fun startOb(mode: String = "first"): OnboardDraft = OnboardDraft(mode = mode, theme = if (mode == "first") "sunset" else "aurora", pinLock = mode == "add")
fun obCanContinue(draft: OnboardDraft?, step: Int): Boolean = draft != null && when (step) {
    0 -> draft.name.trim().isNotEmpty()
    1 -> draft.kit.isNotEmpty()
    else -> true
}
fun obContinueLabel(step: Int): String = if (step == 2) "Start training" else "Continue"
fun finishOnboard(state: AppState, draft: OnboardDraft?, nowMillis: Long): AppState {
    if (draft == null) {
        return state
    }
    val name = draft.name.trim().ifEmpty { "Guest" }
    val id = name.lowercase().replace(Regex("[^a-z0-9]"), "") + nowMillis.toString(36).takeLast(4)
    val profile = Profile(
        id = id,
        name = name,
        identity = AVATAR_IDENTITY[draft.avatar] ?: "unsaid",
        pronouns = draft.pronouns,
        avatar = draft.avatar,
        theme = draft.theme,
        goal = GOAL_SHORT[draft.trainGoal] ?: "Fitness",
        trainGoal = draft.trainGoal,
        kit = draft.kit.toList(),
        plan = starterPlan(draft.trainGoal, draft.kit),
        figures = draft.figures,
        weekGoal = draft.weekGoal,
        pin = draft.pinValue.takeIf { draft.pinLock && it.isNotEmpty() },
        bests = exerciseCatalog(state.custom).associate { it.id to it.base },
    )
    return state.copy(
        profiles = state.profiles + profile,
        current = if (draft.mode == "first") id else state.current,
        owner = if (draft.mode == "first" && state.owner == null) id else state.owner,
    )
}
data class OnboardPinResult(val draft: OnboardDraft?, val state: AppState, val wrongPin: Boolean = false)
fun obPinDigit(state: AppState, draft: OnboardDraft?, digit: String, nowMillis: Long): OnboardPinResult {
    if (draft == null || draft.step != 3) {
        return OnboardPinResult(draft, state)
    }
    val entered = draft.pinBuf + digit
    if (entered.length < 4) {
        return OnboardPinResult(draft.copy(pinBuf = entered), state)
    }
    if (draft.pinPhase == "enter") {
        return OnboardPinResult(draft.copy(pinBuf = "", pinValue = entered, pinPhase = "confirm"), state)
    }
    return if (entered == draft.pinValue) {
        OnboardPinResult(null, finishOnboard(state, draft, nowMillis))
    } else {
        OnboardPinResult(draft.copy(pinBuf = ""), state, true)
    }
}
data class InitialScreen(val state: AppState, val screen: String, val pinTarget: String? = null)
fun initialScreen(state: AppState): InitialScreen {
    if (state.profiles.isEmpty()) {
        return InitialScreen(state, "welcome")
    }
    if (state.current != null && state.me()?.pin.isNullOrEmpty() && state.me() != null) {
        return InitialScreen(state, "tabs")
    }
    val cleared = state.copy(current = null)
    val only = state.profiles.singleOrNull()
    return if (only != null && only.pin.isNullOrEmpty()) {
        InitialScreen(cleared.copy(current = only.id), "tabs")
    } else {
        InitialScreen(cleared, "who")
    }
}
fun pickProfile(state: AppState, id: String): InitialScreen {
    val profile = state.profiles.find { it.id == id } ?: return InitialScreen(state, "who")
    return if (!profile.pin.isNullOrEmpty()) InitialScreen(state, "pin", id) else InitialScreen(state.copy(current = id), "tabs")
}
data class PinResult(val state: AppState, val accepted: Boolean)
fun verifyPin(state: AppState, id: String, pin: String): PinResult {
    val target = state.profiles.find { it.id == id }
    val accepted = target != null && target.pin == pin
    return PinResult(if (accepted) state.copy(current = id) else state, accepted)
}
fun deleteProfile(state: AppState, id: String): AppState {
    val profiles = state.profiles.filterNot { it.id == id }
    return state.copy(
        profiles = profiles,
        current = null,
        owner = if (profiles.isEmpty()) null else if (state.owner == id) profiles.first().id else state.owner,
    )
}
fun removePin(state: AppState, id: String): AppState {
    if (state.me() == null || state.me()?.id != state.owner) {
        return state
    }
    return state.copy(profiles = state.profiles.map { if (it.id == id) it.copy(pin = null) else it })
}

fun setWeekGoal(p: Profile, goal: Int, today: LocalDate): Profile = awardMilestones(
    p.copy(weekGoal = goal, history = p.history.map { if (weekStart(it.date) == weekStart(today.toString())) it.copy(goal = goal) else it }),
    today,
).profile
fun libNewCanSave(name: String, muscle: String): Boolean = name.trim().isNotEmpty() && muscle.isNotEmpty()
fun addCustomExercise(state: AppState, name: String, muscle: String, equip: String = "Dumbbell", nowMillis: Long): AppState {
    if (!libNewCanSave(name, muscle)) {
        return state
    }
    val equipment = equip.ifEmpty { "Dumbbell" }
    val weighted = equipment != "Bodyweight" && equipment != "Bands"
    val exercise = Exercise(
        id = "c-" + nowMillis.toString(36),
        name = name.trim(),
        muscle = muscle,
        equip = equipment,
        base = if (weighted) 20.0 else 0.0,
        reps = if (weighted) 8 else 10,
        custom = true,
    )
    return state.copy(custom = state.custom + exercise, profiles = state.profiles.map { it.copy(bests = it.bests + (exercise.id to exercise.base)) })
}
fun libFilteredList(p: Profile?, custom: List<Exercise> = emptyList(), filter: String = "All", query: String = "", kitOnly: Boolean = true): List<Exercise> {
    val q = query.trim().lowercase()
    val kit = kitOf(p)
    return exerciseCatalog(custom).filter {
        (filter == "All" || it.muscle == filter) &&
            (q.isEmpty() || it.name.lowercase().contains(q)) &&
            (!kitOnly || "Full gym" in kit || kitAllows(it, kit))
    }
}

fun toggleOnboardKit(draft: OnboardDraft, value: String): OnboardDraft {
    val kit = if (value == "No equipment") {
        if (value in draft.kit) listOf("Full gym") else listOf("No equipment")
    } else {
        val equipment = draft.kit.filterNot { it == "No equipment" }
        val toggled = if (value in equipment) equipment.filterNot { it == value } else equipment + value
        toggled.ifEmpty { listOf("Full gym") }
    }
    return draft.copy(kit = kit)
}

fun obHistoryBack(draft: OnboardDraft?): OnboardDraft? = when {
    draft == null -> null
    draft.step == 3 && draft.pinPhase == "confirm" -> draft.copy(pinPhase = "enter", pinBuf = "", pinValue = "")
    draft.step == 3 -> draft.copy(step = 2, pinBuf = "", pinPhase = "enter")
    draft.step == 0 -> null
    else -> draft.copy(step = draft.step - 1)
}

fun nextOnboard(state: AppState, draft: OnboardDraft?, nowMillis: Long): OnboardPinResult {
    if (draft == null) {
        return OnboardPinResult(null, state)
    }
    return when {
        draft.step == 2 && draft.pinLock && draft.mode == "add" -> {
            OnboardPinResult(draft.copy(step = 3, pinBuf = "", pinPhase = "enter"), state)
        }
        draft.step == 2 -> OnboardPinResult(null, finishOnboard(state, draft, nowMillis))
        draft.step < 2 -> OnboardPinResult(draft.copy(step = draft.step + 1), state)
        else -> OnboardPinResult(draft, state)
    }
}

fun kitFilterOn(kitOnly: Boolean?): Boolean = kitOnly != false
