package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.addTodayExercise
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.historyBestLine
import com.clupai.tempo.domain.lastLift
import com.clupai.tempo.domain.liftHistory
import com.clupai.tempo.domain.swapsFor
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import kotlinx.coroutines.delay
import java.time.LocalDate

@Composable
internal fun ExerciseSheetContent(exerciseId: String) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val catalog = exerciseMap(state.custom)
    val ex = catalog[exerciseId] ?: return
    val c = LocalTempoColors.current
    val today = LocalDate.now()
  val hist = liftHistory(p, exerciseId)
    var drawQueued by remember(exerciseId) { mutableStateOf(false) }
    LaunchedEffect(drawQueued) {
        if (drawQueued) {
            delay(1600)
        }
    }
    Column(verticalArrangement = Arrangement.spacedBy(0.dp)) {
        Box(
            Modifier
                .fillMaxWidth()
                .aspectRatio(4f / 5f)
                .clip(Shapes.lg)
                .background(c.surface),
            contentAlignment = Alignment.Center,
        ) {
            if (ex.img != null) {
                artName(ex.img)?.let { Art(it, modifier = Modifier.fillMaxWidth()) }
            } else if (drawQueued) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        TIcon("check", size = 18.dp)
                        Text("Queued", style = TempoType.small, color = c.text)
                    }
                    Text("Tempo draws it once in the house style and keeps it for everyone.", style = TempoType.small, color = c.muted)
                }
            } else {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    TIcon("wand", tint = c.muted)
                    Text("No drawing for this one yet.", style = TempoType.body, color = c.muted)
                    TButton(text = "Draw this one", onClick = { drawQueued = true }, modifier = Modifier.fillMaxWidth(), soft = true)
                }
            }
        }
        SheetTitle(ex.name)
        val facts = buildList {
            add(ex.muscle)
            add(ex.equip.lowercase())
            ex.tag?.let { add(it.lowercase()) }
        }
        SheetMeta(facts.joinToString(", "))
        if (hist.isNotEmpty()) {
            val best = historyBestLine(p, exerciseId, catalog)
            val last = lastLift(p, exerciseId)!!
            Column(Modifier.padding(top = 16.dp)) {
                if (best != null) {
                    Text(best, style = TempoType.bodyStrong, color = c.text)
                }
                Text(
                    "Last time ${fmtSets(exerciseId, last.sets, catalog)}, ${fmtDate(last.date)}",
                    style = TempoType.small,
                    color = c.muted,
                    modifier = Modifier.padding(top = 6.dp),
                )
                TextLink("See every session", onClick = {
                    tempo.sheets.close()
                    tempo.nav.go(Screen.Lift(exerciseId), NavKind.Forward)
                })
            }
        }
        val swaps = swapsFor(exerciseId, p, catalog = catalog).take(3)
        if (swaps.isNotEmpty()) {
            Column(Modifier.padding(top = 22.dp)) {
                Text("Swaps that fit", style = TempoType.bodyStrong, color = c.text, modifier = Modifier.padding(bottom = 12.dp))
                for (s in swaps) {
                    SwapRow(s, onClick = { tempo.sheets.open { ExerciseSheetContent(s.id) } })
                }
            }
        }
        if (ex.custom && ex.cues.isEmpty()) {
            Text("No cues yet. Add your own later.", style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 26.dp, bottom = 28.dp))
        } else {
            Column(Modifier.padding(top = 20.dp, bottom = 20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ex.cues.forEachIndexed { index, cue ->
                    Text("${index + 1}. $cue", style = TempoType.body, color = c.text)
                }
            }
        }
        TButton(
            text = "Add to today",
            icon = "plus",
            onClick = {
                tempo.store.update { s ->
                    val prof = s.me() ?: return@update s
                    s.copy(profiles = s.profiles.map { if (it.id == prof.id) addTodayExercise(prof, exerciseId, today, catalog) else it })
                }
                tempo.sheets.close()
                tempo.toasts.show("plus", "${ex.name} added", "It's in today's workout")
            },
            modifier = Modifier.fillMaxWidth().padding(top = 8.dp),
        )
    }
}

@Composable
private fun SwapRow(ex: com.clupai.tempo.data.Exercise, onClick: () -> Unit) {
    val c = LocalTempoColors.current
    Row(
        Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 56.dp)
            .press(onClick, label = ex.name)
            .padding(vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(52.dp).clip(Shapes.md).background(c.surface2), contentAlignment = Alignment.Center) {
            if (ex.img != null) {
                artName(ex.img)?.let { Art(it, modifier = Modifier.size(52.dp)) }
            } else {
                TIcon("dumbbell", tint = c.muted)
            }
        }
        Column(Modifier.weight(1f)) {
            Text(ex.name, style = TempoType.bodyStrong, color = c.text)
            Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted)
        }
        TIcon("chevron", tint = c.muted, size = 18.dp)
    }
}