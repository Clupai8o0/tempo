package com.clupai.tempo.ui.screens.workout

import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.MUSCLE_ICON
import com.clupai.tempo.domain.MUSCLE_WHY
import com.clupai.tempo.domain.WK_TIME_CHIPS
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.isQuietDay
import com.clupai.tempo.domain.lastLift
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.previewKeptItems
import com.clupai.tempo.domain.previewRows
import com.clupai.tempo.domain.sessionPlan
import com.clupai.tempo.domain.startWorkout
import com.clupai.tempo.domain.targetLine
import com.clupai.tempo.domain.wkItemMins
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.TempoType

@Composable
fun PreviewScreenContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = rememberToday()
    WorkoutScale(state.bigText) {
        val catalog = exerciseMap(state.custom)
        val initial = previewRows(p, today, catalog = catalog)
        var budget by remember { mutableIntStateOf(initial.full) }
        LaunchedEffect(p.id, today) {
            budget = previewRows(p, today, catalog = catalog).full
        }
        val data = previewRows(p, today, budget, catalog)
        val kept = data.rows.filter { it.kept == true }
        val startMins = kept.sumOf { wkItemMins(it, catalog) }
        val full = data.full
        val c = LocalTempoColors.current
        Column(Modifier.fillMaxSize().statusBarsPadding()) {
            Column(
                Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = Dimens.gutter),
            ) {
                Row(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
                    TIconButton(icon = "back", label = "Back", onClick = { tempo.nav.back() })
                }
                Text(sessionPlan(p, today).name, style = TempoType.title, color = c.text)
                Text(
                    "${kept.size} move${if (kept.size == 1) "" else "s"}, about $startMins minutes",
                    style = TempoType.body,
                    color = c.muted,
                    modifier = Modifier.padding(top = 8.dp),
                )
                if (isQuietDay(p, today)) {
                    Text(
                        "Easy day. Lighter weights, records stay quiet.",
                        style = TempoType.body,
                        color = c.muted,
                        modifier = Modifier.padding(top = 10.dp, bottom = 24.dp),
                    )
                }
                Text("How long have you got?", style = TempoType.small, color = c.muted, modifier = Modifier.padding(bottom = 10.dp))
                // .opt-row wraps (flex-wrap) instead of squeezing a chip onto two lines.
                FlowRow(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    OptChoice("Full, $full min", budget == full) { budget = full }
                    WK_TIME_CHIPS.filter { it < full }.forEach { m ->
                        OptChoice("$m min", budget == m) { budget = m }
                    }
                }
                data.rows.forEachIndexed { i, row ->
                    PreviewPlanRow(
                        p,
                        row,
                        catalog,
                        dayOne = p.history.isEmpty(),
                        onOpen = {
                            tempo.sheets.open {
                                ExerciseSheet(
                                    row.id,
                                    p,
                                    state.custom,
                                    inWorkoutBlock = null,
                                    onSwapFromSheet = null,
                                    onAddToday = null,
                                    onLift = {
                                        tempo.sheets.close()
                                        tempo.nav.go(Screen.Lift(it))
                                    },
                                    onSwapPick = {
                                        tempo.sheets.close()
                                        tempo.sheets.open {
                                            ExerciseSheet(it, p, state.custom, null, null, null, { id ->
                                                tempo.sheets.close()
                                                tempo.nav.go(Screen.Lift(id))
                                            }, null)
                                        }
                                    },
                                )
                            }
                        },
                    )
                }
            }
            TButton(
                "Start, about $startMins minutes",
                {
                    val items = previewKeptItems(data.rows)
                    val now = System.currentTimeMillis()
                    tempo.store.update { startWorkout(it, today, now, items) }
                    tempo.nav.go(Screen.Workout)
                },
                Modifier.fillMaxWidth().navigationBarsPadding().padding(Dimens.gutter),
            )
        }
    }
}

@Composable
private fun PreviewPlanRow(
    p: com.clupai.tempo.data.Profile,
    row: com.clupai.tempo.data.PlanItem,
    catalog: Map<String, com.clupai.tempo.data.Exercise>,
    dayOne: Boolean,
    onOpen: () -> Unit,
) {
    val e = catalog.getValue(row.id)
    val cut = row.cut == true
    val kept = row.kept == true
    val sets = if (kept) row.setsToday ?: row.sets else row.sets
    var sub = targetLine(row.id, sets, p, rememberToday(), row, catalog)
    if (kept && (row.setsToday ?: row.sets) < row.sets) {
        sub += ". ${row.setsToday} sets today"
    }
    val bump = p.nextBump?.get(row.id)?.takeIf { kept && it != 0.0 }?.let { "+${number(it)} kg, felt easy last time" }
    Column {
        ListRow(
            e.name,
            {
                if (cut) {
                    StrikethroughTarget(targetLine(row.id, row.sets, p, rememberToday(), row, catalog))
                    Text("Cut today", style = TempoType.small, color = LocalTempoColors.current.muted)
                } else {
                    Text(sub, style = TempoType.body, color = LocalTempoColors.current.text2)
                    if (bump != null) {
                        Text(bump, style = TempoType.small, color = LocalTempoColors.current.accent)
                    }
                    when {
                        dayOne -> Text(MUSCLE_WHY[e.muscle] ?: "A solid move for today.", style = TempoType.small, color = LocalTempoColors.current.muted)
                        else -> lastLift(p, row.id)?.let { ll ->
                            Text("Last time ${fmtSets(row.id, ll.sets, catalog)}", style = TempoType.small, color = LocalTempoColors.current.muted)
                        }
                    }
                }
            },
            onOpen,
            img = e.img,
            muscleIcon = MUSCLE_ICON[e.muscle] ?: "body",
        )
    }
}