package com.clupai.tempo.data

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
data class AppState(
    val v: Int = 3,
    val current: String? = null,
    val owner: String? = null,
    val calm: Boolean = false,
    val haptics: Boolean = true,
    val profiles: List<Profile> = emptyList(),
    val custom: List<Exercise> = emptyList(),
    val restSound: Boolean = true,
    val bigText: Boolean = false,
    val workout: Workout? = null,
    val summary: Summary? = null
)
@Serializable
data class Profile(
    val id: String = "",
    val name: String = "",
    val identity: String = "unsaid",
    val pronouns: String = "they/them",
    val avatar: String = "initials",
    val theme: String = "sunset",
    val goal: String = "Consistency",
    val figures: String = "me",
    val weekGoal: Int = 3,
    val history: List<Session> = emptyList(),
    val bests: Map<String, Double> = emptyMap(),
    val milestones: List<String> = emptyList(),
    val totalSets: Int = 0,
    val totalPrs: Int = 0,
    val totalVolume: Double = 0.0,
    val today: Today? = null,
    val pin: String? = null,
    val kit: List<String> = emptyList(),
    val trainGoal: String? = null,
    val plan: Plan? = null,
    val plans: List<Plan> = emptyList(),
    val week: Map<String, String> = emptyMap(),
    val hurt: Hurt? = null,
    val brk: Break? = null,
    val nextBump: Map<String, Double>? = null,
    val nextHint: NextHint? = null
)
@Serializable
data class Today(
    val date: String = "",
    val sets: Int = 0,
    val prs: Int = 0,
    val finished: Boolean = false,
    val easy: Boolean = false,
    val extra: List<String> = emptyList()
)
@Serializable
data class Plan(
    val name: String = "",
    val items: List<PlanItem> = emptyList(),
    val id: String? = null
)
@Serializable
data class PlanItem(
    val id: String,
    val sets: Int = 3,
    val reps: Int? = null,
    val w: Double? = null,
    val setsToday: Int? = null,
    val kept: Boolean? = null,
    val cut: Boolean? = null
)
@Serializable
data class Session(
    val date: String = "",
    val ex: List<String> = emptyList(),
    val sets: Int = 0,
    val volume: Double = 0.0,
    val prs: Int = 0,
    val hour: Int = 0,
    val goal: Int? = null,
    val mins: Int = 0,
    val feel: String? = null,
    val lifts: Map<String, List<LiftSet>>? = null,
    val prBy: Map<String, Int>? = null,
    val quiet: Boolean = false
)
@Serializable
data class LiftSet(
    val w: Double = 0.0,
    val r: Int = 0
)
@Serializable
data class WorkoutSet(
    val w: Double = 0.0,
    val r: Int = 0,
    val done: Boolean = false,
    val pr: Boolean = false,
    val at: Int? = null,
    val day: String? = null
)
@Serializable
data class WorkoutBlock(
    val id: String,
    val sets: List<WorkoutSet> = emptyList()
)
@Serializable
data class Workout(
    val started: Long = 0,
    val prs: Int = 0,
    val prevBests: Map<String, Double> = emptyMap(),
    val seq: Int = 0,
    val profileSnap: String? = null,
    val quiet: Boolean = false,
    val hold: Hold? = null,
    val blocks: List<WorkoutBlock> = emptyList(),
    val milestones: List<Milestone> = emptyList()
)
@Serializable
data class Hold(
    val bi: Int,
    val si: Int,
    val left: Int,
    val target: Int,
    val started: Long
)
@Serializable
data class Summary(
    val heroNum: Double = 0.0,
    val heroIsVolume: Boolean = false,
    val heroUnit: String = "",
    val heroNote: String = "",
    val sets: Int = 0,
    val reps: Int = 0,
    val volume: Double = 0.0,
    val mins: Int = 0,
    val prs: Int = 0,
    val milestones: List<Milestone> = emptyList(),
    val weekDone: Int = 0,
    val weekGoal: Int = 3,
    val feel: String = "Good",
    val workoutSnap: Workout? = null
)
@Serializable
data class Hurt(
    val area: String,
    val until: String = ""
)
@Serializable
data class Break(
    val until: String = ""
)
@Serializable
data class NextHint(
    val text: String,
    val date: String
)
@Serializable
data class Milestone(
    val id: String,
    val name: String,
    val icon: String,
    val how: String
)
@Serializable
data class Exercise(
    val id: String,
    val name: String,
    val muscle: String,
    val equip: String,
    val img: String? = null,
    val base: Double = 0.0,
    val reps: Int = 10,
    val cues: List<String> = emptyList(),
    val tag: String? = null,
    val hold: Boolean = false,
    val custom: Boolean = false
)

fun AppState.me(): Profile? = profiles.find { it.id == current }
fun AppState.themeId(): String = me()?.theme ?: "sunset"
fun freshState(): AppState = AppState()
val StateJson = Json {
    ignoreUnknownKeys = true
    encodeDefaults = true
    coerceInputValues = true
}
fun encodeState(state: AppState): String = StateJson.encodeToString(state)
fun decodeState(value: String): AppState {
    val state = StateJson.decodeFromString<AppState>(value)
    return state.copy(profiles = state.profiles.map { profile ->
        profile.copy(history = profile.history.map { session ->
            if (session.goal == null || session.goal == 0) {
                session.copy(goal = profile.weekGoal)
            } else {
                session
            }
        })
    })
}
