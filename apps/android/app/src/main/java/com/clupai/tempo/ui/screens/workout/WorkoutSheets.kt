package com.clupai.tempo.ui.screens.workout

import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.AppState
import com.clupai.tempo.data.Exercise
import com.clupai.tempo.data.Profile
import com.clupai.tempo.domain.MUSCLE_ICON
import com.clupai.tempo.domain.MILESTONES
import com.clupai.tempo.domain.WorkoutProgress
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.historyBestLine
import com.clupai.tempo.domain.lastLift
import com.clupai.tempo.domain.liftHistory
import com.clupai.tempo.domain.milestoneLeft
import com.clupai.tempo.domain.swapsFor
import com.clupai.tempo.domain.weekLine
import com.clupai.tempo.domain.workoutAddChoices
import com.clupai.tempo.domain.workoutIds
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

@Composable
fun WeekGoalSheet(p: Profile, today: LocalDate, onGoal: (Int) -> Unit, onDone: () -> Unit) {
    val c = LocalTempoColors.current
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Your week goal", style = TempoType.title, color = c.text)
        Text("Resets every Monday. Changing it never resets your record.", style = TempoType.body, color = c.muted)
        Text("Days a week", style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 8.dp))
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            (1..7).forEach { n ->
                OptChoice("$n", p.weekGoal == n) { onGoal(n) }
            }
        }
        GoalCard(p, today, weekLine(p, today))
        TButton("Done", onDone, Modifier.fillMaxWidth().padding(top = 8.dp))
    }
}

@Composable
fun LeaveWorkoutSheet(onLeave: () -> Unit, onKeep: () -> Unit) {
    val c = LocalTempoColors.current
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text("Leave this workout?", style = TempoType.title, color = c.text)
        Text("Sets you ticked here won't be saved.", style = TempoType.body, color = c.muted)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            TButton("Leave", onLeave, Modifier.weight(1f), soft = true)
            TButton("Keep going", onKeep, Modifier.weight(1f))
        }
    }
}

@Composable
fun FinishConfirmSheet(progress: WorkoutProgress, onFinish: () -> Unit, onKeep: () -> Unit) {
    val c = LocalTempoColors.current
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(progress.confirmTitle, style = TempoType.title, color = c.text)
        Text(progress.confirmMessage, style = TempoType.body, color = c.muted)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            TButton("Finish now", onFinish, Modifier.weight(1f), soft = true)
            TButton("Keep going", onKeep, Modifier.weight(1f))
        }
    }
}

@Composable
fun ExerciseSheet(
    id: String,
    p: Profile,
    custom: List<Exercise>,
    inWorkoutBlock: Int?,
    onSwapFromSheet: (() -> Unit)?,
    onAddToday: (() -> Unit)?,
    onLift: ((String) -> Unit)?,
    onSwapPick: ((String) -> Unit)?,
) {
    val c = LocalTempoColors.current
    val catalog = exerciseMap(custom)
    val e = catalog.getValue(id)
    val facts = buildList {
        add(e.muscle)
        add(e.equip.lowercase())
        e.tag?.let { add(it.lowercase()) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(
            Modifier.fillMaxWidth().height(280.dp).clip(Shapes.lg).background(c.surface2),
            contentAlignment = Alignment.Center,
        ) {
            val key = artKey(e.img)
            if (key != null) {
                Art(key, Modifier.fillMaxWidth().height(280.dp))
            } else {
                var queued by remember(id) { mutableStateOf(false) }
                if (queued) {
                    // Same copy as the library sheet once a drawing is queued.
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                            TIcon("check", size = 18.dp)
                            Text("Queued", style = TempoType.small, color = c.text)
                        }
                        Text("Tempo draws it once in the house style and keeps it for everyone.", style = TempoType.small, color = c.muted, textAlign = TextAlign.Center)
                    }
                } else {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        TIcon("wand", tint = c.muted, size = 40.dp)
                        Text("No drawing for this one yet.", style = TempoType.body, color = c.muted, textAlign = TextAlign.Center)
                        TButton("Draw this one", onClick = { queued = true }, soft = true)
                    }
                }
            }
        }
        Text(e.name, style = TempoType.title, color = c.text)
        Text(facts.joinToString(", "), style = TempoType.body, color = c.muted)
        val hist = liftHistory(p, id)
        if (hist.isNotEmpty()) {
            val best = historyBestLine(p, id, catalog)
            val last = lastLift(p, id)
            Column(Modifier.padding(vertical = 8.dp)) {
                if (best != null) {
                    Text(best, style = TempoType.bodyStrong, color = c.text)
                }
                if (last != null) {
                    Text(
                        "Last time ${fmtSets(id, last.sets, catalog)}, ${fmtDate(last.date)}",
                        style = TempoType.small,
                        color = c.muted,
                        modifier = Modifier.padding(top = 4.dp),
                    )
                }
                if (inWorkoutBlock == null && onLift != null) {
                    LinkText("See every session", onClick = { onLift(id) })
                }
            }
        }
        if (inWorkoutBlock == null) {
            val swaps = swapsFor(id, p, emptyList(), catalog).take(3)
            if (swaps.isNotEmpty()) {
                Text("Swaps that fit", style = TempoType.section, color = c.text, modifier = Modifier.padding(top = 12.dp))
                swaps.forEach { ex ->
                    ListRow(ex.name, { Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted) }, { onSwapPick?.invoke(ex.id) ?: onAddToday?.invoke() }, img = ex.img, muscleIcon = MUSCLE_ICON[ex.muscle] ?: "body")
                }
            }
        }
        if (e.custom && e.cues.isEmpty()) {
            Text("No cues yet. Add your own later.", style = TempoType.body, color = c.muted, modifier = Modifier.padding(vertical = 20.dp))
        } else {
            Column(Modifier.padding(vertical = 20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                e.cues.forEachIndexed { i, cue ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("${i + 1}", style = TempoType.section, color = c.muted)
                        Text(cue, style = TempoType.body, color = c.text)
                    }
                }
            }
        }
        if (inWorkoutBlock != null && onSwapFromSheet != null) {
            TButton("Swap for something else", onSwapFromSheet, Modifier.fillMaxWidth())
        } else if (onAddToday != null) {
            TButton("Add to today", onAddToday, Modifier.fillMaxWidth(), icon = "plus")
        }
    }
}

@Composable
fun WorkoutSwapSheet(blockIndex: Int, state: AppState, p: Profile, today: LocalDate, onSwap: (String) -> Unit, onClose: () -> Unit) {
    val c = LocalTempoColors.current
    val w = state.workout ?: return
    val b = w.blocks.getOrNull(blockIndex) ?: return
    val catalog = exerciseMap(state.custom)
    val list = swapsFor(b.id, p, workoutIds(w), catalog).take(5)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Swap ${catalog.getValue(b.id).name}", style = TempoType.title, color = c.text)
        Text("Same muscles, what you have nearby.", style = TempoType.body, color = c.muted)
        if (list.isEmpty()) {
            Text("Nothing else fits your kit for this muscle.", style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 12.dp))
            TButton("Close", onClose, Modifier.fillMaxWidth().padding(top = 16.dp))
        } else {
            list.forEach { ex ->
                ListRow(ex.name, { Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted) }, { onSwap(ex.id) }, img = ex.img, muscleIcon = MUSCLE_ICON[ex.muscle] ?: "body")
            }
        }
    }
}

@Composable
fun WorkoutAddSheet(state: AppState, onAdd: (String) -> Unit) {
    val c = LocalTempoColors.current
    var query by remember { mutableStateOf("") }
    val choices = workoutAddChoices(state, query)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Add exercise", style = TempoType.title, color = c.text)
        Row(
            Modifier.fillMaxWidth().height(54.dp).clip(Shapes.pill).background(c.surface).padding(horizontal = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            TIcon("search", tint = c.muted, size = 20.dp)
            BasicTextField(
                value = query,
                onValueChange = { query = it },
                textStyle = TempoType.body.copy(color = c.text),
                modifier = Modifier.weight(1f),
                singleLine = true,
                decorationBox = { inner ->
                    if (query.isEmpty()) {
                        Text("Search", style = TempoType.body, color = c.muted)
                    }
                    inner()
                },
            )
        }
        val pool = choices.fit + choices.other
        if (pool.isEmpty()) {
            Text("No matches.", style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 16.dp))
        } else {
            Column(Modifier.height(320.dp).verticalScroll(rememberScrollState())) {
                choices.fit.forEach { ex ->
                    ListRow(ex.name, { Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted) }, { onAdd(ex.id) }, img = ex.img, muscleIcon = MUSCLE_ICON[ex.muscle] ?: "body")
                }
                if (choices.other.isNotEmpty()) {
                    Text("Needs other kit", style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 16.dp, bottom = 8.dp))
                    choices.other.forEach { ex ->
                        ListRow(ex.name, { Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted) }, { onAdd(ex.id) }, img = ex.img, muscleIcon = MUSCLE_ICON[ex.muscle] ?: "body")
                    }
                }
            }
        }
    }
}

@Composable
fun MilestonePreviewSheet(id: String, p: Profile) {
    val c = LocalTempoColors.current
    val m = MILESTONES.find { it.id == id } ?: return
    val got = id in p.milestones
    Column(horizontalAlignment = Alignment.Start, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(Modifier.size(64.dp).clip(Shapes.pill).background(c.surface2), contentAlignment = Alignment.Center) {
            TIcon(m.icon, tint = c.accent, size = 28.dp)
        }
        Text(m.name, style = TempoType.title, color = c.text)
        Text(m.how, style = TempoType.body, color = c.muted)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            TIcon(if (got) "check" else "lock", size = 16.dp, tint = c.text)
            Text(if (got) "Earned" else milestoneLeft(m, p), style = TempoType.bodyStrong, color = c.text)
        }
    }
}