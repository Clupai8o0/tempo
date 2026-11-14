package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.bestLiftRowLine
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.exercisesWithLifts
import com.clupai.tempo.domain.gain12Week
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.progressData
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.util.Locale

@Composable
internal fun ProgressTabBody() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = LocalDate.now()
    val catalog = exerciseMap(state.custom)
    val data = progressData(p, today, catalog, Locale.getDefault())
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        TabScrollColumn {
            if (data.empty) {
                TempoTopBar("Progress", "")
                Text(data.statement, style = TempoType.title.copy(color = LocalTempoColors.current.muted), modifier = Modifier.padding(bottom = 8.dp))
                SecHead("Weekly volume", trailing = "Last 8 weeks")
                VolumeChartEmpty()
                Text(
                    "Bests, weeks and skills fill in as you log.",
                    style = TempoType.body,
                    color = LocalTempoColors.current.muted,
                    modifier = Modifier.padding(top = 20.dp),
                )
            } else {
                TempoTopBar("Progress", "Last 12 weeks")
                ProgressStatement(data, p, today, catalog)
                SecHead("Weekly volume", trailing = "kg, last 8 weeks")
                VolumeChart(data.weekly)
                SecHead("Training days", trailing = "Last 5 weeks")
                TrainingHeat(data.calendar)
                SecHead("Your lifts")
                for (ex in exercisesWithLifts(p, catalog)) {
                    LiftRow(ex, p, today, catalog)
                }
                SecHead("Sets per muscle", trailing = "Last 30 days")
                MuscleBars(data.muscles)
                if (data.muscleNote.isNotEmpty()) {
                    Text(data.muscleNote, style = TempoType.body, color = LocalTempoColors.current.muted, modifier = Modifier.padding(top = 14.dp))
                }
            }
        }
    }
}

@Composable
private fun LiftRow(ex: com.clupai.tempo.data.Exercise, p: com.clupai.tempo.data.Profile, today: LocalDate, catalog: Map<String, com.clupai.tempo.data.Exercise>) {
    val c = LocalTempoColors.current
    val nav = LocalTempo.current.nav
    val tempo = LocalTempo.current
    val gain = gain12Week(p, ex.id, today, catalog)
    Row(
        Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 56.dp)
            .press(
                onClick = {
                    if (tempo.sheets.isOpen) tempo.sheets.close()
                    nav.go(Screen.Lift(ex.id), NavKind.Forward)
                },
                label = ex.name,
            )
            .padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(ex.name, style = TempoType.bodyStrong, color = c.text)
            Text(bestLiftRowLine(p, ex.id, catalog), style = TempoType.small, color = c.muted)
        }
        if (gain != null) {
            Text("+${number(gain.gain)} kg", style = TempoType.small, color = c.text2)
        }
    }
}