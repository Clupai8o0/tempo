package com.clupai.tempo.domain

import com.clupai.tempo.data.*

val IDENTITIES = listOf(
    mapOf("id" to "woman", "label" to "Woman"),
    mapOf("id" to "man", "label" to "Man"),
    mapOf("id" to "nonbinary", "label" to "Non-binary"),
    mapOf("id" to "unsaid", "label" to "Prefer not to say"),
)
val PRONOUNS = mapOf(
    "she/her" to mapOf("subj" to "she", "poss" to "her"),
    "he/him" to mapOf("subj" to "he", "poss" to "his"),
    "they/them" to mapOf("subj" to "they", "poss" to "their"),
    "any" to mapOf("subj" to "they", "poss" to "their"),
    "name" to null,
)
val AVATARS = listOf("avatar-woman", "avatar-man", "avatar-nb", "avatar-older", "initials")
val HERO_FOR = mapOf("woman" to "squat", "man" to "deadlift", "nonbinary" to "pushup", "unsaid" to "swing")
/** Every hero lift is drawn for every figure, as `<art>-<figure>` (docs/15: no lift belongs to one gender). */
val HERO_ART = mapOf("squat" to "squat", "deadlift" to "deadlift", "pushup" to "pushup", "swing" to "kettlebell")
val HERO_FIGURE = mapOf("woman" to "woman", "man" to "man", "nonbinary" to "nb", "unsaid" to "older")
val EXERCISES = listOf(
    Exercise(id = "squat", name = "Back squat", muscle = "Legs", equip = "Barbell", img = "squat-woman", base = 60.0, reps = 5, cues = listOf(
        "Bar sits on the upper back, not the neck",
        "Brace, then sit between your heels",
        "Knees track over the toes",
        "Drive the floor away to stand",
    )),
    Exercise(id = "deadlift", name = "Deadlift", muscle = "Back", equip = "Barbell", img = "deadlift-man", base = 100.0, reps = 5, cues = listOf(
        "Bar over mid-foot",
        "Pull the slack out before the lift",
        "Push the floor, hips and chest rise together",
        "Lock out tall, no lean back",
    )),
    Exercise(id = "pushup", name = "Push-up", muscle = "Chest", equip = "Bodyweight", img = "pushup-nb", base = 0.0, reps = 10, cues = listOf(
        "Hands just wider than shoulders",
        "One straight line, head to heel",
        "Chest to a fist from the floor",
        "Spread the floor apart as you press",
    )),
    Exercise(id = "swing", name = "Kettlebell swing", muscle = "Glutes", equip = "Kettlebell", img = "kettlebell-older", base = 16.0, reps = 15, cues = listOf(
        "Hike the bell back like a football",
        "Snap the hips, arms are just ropes",
        "Float to chest height",
        "Let it fall, then hinge again",
    )),
    Exercise(id = "press", name = "Seated dumbbell press", muscle = "Shoulders", equip = "Dumbbell", img = "press-wheelchair", tag = "Seated friendly", base = 14.0, reps = 8, cues = listOf(
        "Sit tall, ribs down",
        "Start at shoulder height, palms forward",
        "Press up and slightly in",
        "Control the way down",
    )),
    Exercise(id = "pullup", name = "Pull-up", muscle = "Back", equip = "Bodyweight", img = "pullup-woman", base = 0.0, reps = 6, cues = listOf(
        "Full hang to start",
        "Pull the elbows down to your pockets",
        "Chin clears the bar",
        "Lower all the way, no kipping",
    )),
    Exercise(id = "bench", name = "Bench press", muscle = "Chest", equip = "Barbell", img = null, base = 50.0, reps = 5, cues = listOf(
        "Eyes under the bar",
        "Shoulder blades pinned back",
        "Touch low on the chest",
        "Press back over the shoulders",
    )),
    Exercise(id = "rdl", name = "Romanian deadlift", muscle = "Legs", equip = "Barbell", img = null, base = 60.0, reps = 8, cues = listOf(
        "Soft knees",
        "Push the hips back",
        "Bar slides down the thighs",
        "Stop when the hamstrings pull",
    )),
    Exercise(id = "row", name = "Cable row", muscle = "Back", equip = "Cable", img = null, base = 45.0, reps = 10, cues = listOf(
        "Sit tall",
        "Lead with the elbows",
        "Squeeze the shoulder blades",
        "Reach long on the return",
    )),
    Exercise(id = "plank", name = "Plank", muscle = "Core", equip = "Bodyweight", img = null, base = 0.0, reps = 45, hold = true, cues = listOf(
        "Elbows under shoulders",
        "Squeeze glutes and quads",
        "Breathe behind the brace",
        "Hold the line",
    )),
    Exercise(id = "curl", name = "Dumbbell curl", muscle = "Arms", equip = "Dumbbell", img = null, base = 10.0, reps = 12, cues = listOf(
        "Elbows pinned",
        "Turn the pinky up at the top",
        "No swing",
        "Slow on the way down",
    )),
    Exercise(id = "hipthrust", name = "Hip thrust", muscle = "Glutes", equip = "Barbell", img = null, base = 70.0, reps = 10, cues = listOf(
        "Bench under the shoulder blades",
        "Chin tucked",
        "Drive through the heels",
        "Pause at the top",
    ))
)
val EX = EXERCISES.associateBy { it.id }
val MUSCLES = listOf("All", "Legs", "Back", "Chest", "Shoulders", "Glutes", "Core", "Arms")
val MUSCLE_ICON = mapOf(
    "Legs" to "body",
    "Back" to "body",
    "Chest" to "body",
    "Shoulders" to "body",
    "Glutes" to "body",
    "Core" to "target",
    "Arms" to "dumbbell",
)
val TEMPLATE = Plan(name = "Full body A", items = listOf(PlanItem("squat", 3), PlanItem("pushup", 3), PlanItem("pullup", 3), PlanItem("swing", 3)))
val OB_GOALS = listOf("Get stronger", "Move better and feel well", "Learn a skill", "Get back into it")
val OB_KIT = listOf("Full gym", "Home dumbbells", "Bands", "Seated setup", "No equipment")
val GOAL_ICONS = mapOf("Get stronger" to "target", "Move better and feel well" to "heart", "Learn a skill" to "compass", "Get back into it" to "sparkle")
val GOAL_SHORT = mapOf("Get stronger" to "Strength", "Move better and feel well" to "Fitness", "Learn a skill" to "Skills", "Get back into it" to "Consistency")
val GOAL_ORDER = mapOf(
    "stronger" to listOf("squat", "deadlift", "bench", "hipthrust", "row", "rdl", "curl", "swing", "press", "pullup", "pushup", "plank"),
    "well" to listOf("plank", "swing", "pushup", "row", "curl", "press", "squat", "rdl", "pullup", "deadlift", "bench", "hipthrust"),
    "skill" to listOf("pullup", "swing", "press", "pushup", "squat", "deadlift", "row", "curl", "bench", "plank", "rdl", "hipthrust"),
    "back" to listOf("pushup", "plank", "swing", "press", "row", "curl", "squat", "rdl", "pullup", "deadlift", "bench", "hipthrust"),
)
val GOAL_KEY = mapOf("Get stronger" to "stronger", "Move better and feel well" to "well", "Learn a skill" to "skill", "Get back into it" to "back")
val AVATAR_IDENTITY = mapOf("avatar-woman" to "woman", "avatar-man" to "man", "avatar-nb" to "nonbinary", "avatar-older" to "unsaid", "initials" to "unsaid")
val PORTRAITS = listOf("avatar-woman", "avatar-man", "avatar-nb", "avatar-older")
val SEATED_IDS = listOf("press", "row", "curl", "pushup")
val NEAR_MUSCLE = mapOf(
    "Legs" to listOf("Glutes"),
    "Glutes" to listOf("Legs"),
    "Back" to listOf("Arms"),
    "Chest" to listOf("Shoulders", "Arms"),
    "Shoulders" to listOf("Chest"),
    "Arms" to listOf("Back", "Chest"),
    "Core" to listOf("Glutes"),
)
val MUSCLE_WHY = mapOf(
    "Legs" to "Strong legs and balance.",
    "Back" to "A strong back for daily life.",
    "Chest" to "Push strength for everyday tasks.",
    "Shoulders" to "Stable shoulders overhead.",
    "Glutes" to "Power from the hips.",
    "Core" to "A steady core under load.",
    "Arms" to "Arms that keep up with the work.",
)
val WK_TIME_CHIPS = listOf(45, 30, 20)
val LIB_EQUIP = listOf("Barbell", "Dumbbell", "Kettlebell", "Cable", "Machine", "Bands", "Bodyweight")
val PROG_MUSCLES = listOf("Legs", "Back", "Chest", "Shoulders", "Glutes", "Core", "Arms")
val ISO_DAYS = listOf("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
val ISO_SHORT = listOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")
val ISO_LETTER = listOf("M", "T", "W", "T", "F", "S", "S")
val AREA_LOADS = mapOf(
    "Knee" to listOf("squat", "rdl", "swing", "hipthrust"),
    "Back" to listOf("deadlift", "rdl", "squat", "swing", "row"),
    "Shoulder" to listOf("press", "bench", "pushup", "pullup"),
    "Elbow" to listOf("curl", "pullup", "pushup", "bench"),
    "Wrist" to listOf("pushup", "bench", "press", "curl"),
    "Hip" to listOf("squat", "deadlift", "rdl", "hipthrust", "swing"),
    "Ankle" to listOf("squat", "swing"),
    "Neck" to listOf("press", "deadlift"),
)

/** User exercises follow the built-ins; matching ids replace the built-in definition. */
fun exerciseCatalog(custom: List<Exercise> = emptyList()): List<Exercise> = (EXERCISES + custom).distinctBy { it.id }
fun exerciseMap(custom: List<Exercise> = emptyList()): Map<String, Exercise> = exerciseCatalog(custom).associateBy { it.id }
fun portraitLabel(file: String, index: Int): String = "Portrait ${index + 1}, ${file.removePrefix("avatar-").replace('-', ' ')}"
val MILESTONES = listOf(
    Milestone("first", "First session", "star", "Finish one workout."),
    Milestone("firstpr", "First new best", "bolt", "Beat a personal best."),
    Milestone("weekgoal", "Week goal hit", "calendar", "Hit your week goal."),
    Milestone("back", "Back at it", "heart", "A session after a 14 day break."),
    Milestone("s10", "10 sessions", "check", "Finish 10 workouts."),
    Milestone("s25", "25 sessions", "check", "Finish 25 workouts."),
    Milestone("tonne", "Ten tonne", "weight", "Move 10,000 kg in total."),
    Milestone("explorer", "Explorer", "compass", "Try 5 different exercises.")
)
