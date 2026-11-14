package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.FixDraft
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.fmtK
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.liftDetail
import com.clupai.tempo.domain.liftHistory
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.topSet
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable
internal fun LiftScreenBody(exerciseId: String) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val catalog = exerciseMap(state.custom)
    val ex = catalog[exerciseId] ?: return
    val today = LocalDate.now()
    val detail = liftDetail(p, exerciseId, today, catalog, Locale.getDefault()) ?: return
    var fixDraft by remember(exerciseId) { mutableStateOf<FixDraft?>(null) }
    val c = LocalTempoColors.current
    val locale = Locale.getDefault()
    Column(
        Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .verticalScroll(rememberScrollState())
            .padding(Dimens.gutter),
    ) {
        TIconButton("back", "Back", onClick = { tempo.nav.back() })
        Text(ex.name, style = TempoType.title, color = c.text, modifier = Modifier.padding(top = 12.dp))
        Text("Best set each session, last 12 weeks", style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 10.dp))
        detail.chart?.let { LiftLineChart(it) }
        Column(Modifier.padding(top = 24.dp)) {
            detail.best?.let { row ->
                val t = detail.bestSet ?: topSet(row.sets)
                if (t != null) {
                    PrRow("Best set", bestSetValue(ex, t), fmtDate(row.date))
                }
            }
            detail.most?.let { row ->
                val sub = fmtDate(row.date)
                val value = when {
                    ex.base > 0 -> "${fmtK(detail.mostValue)} kg"
                    ex.hold -> "${detail.mostValue.toInt()} s"
                    else -> "${detail.mostValue.toInt()} reps"
                }
                PrRow("Most in one session", value, sub)
            }
            PrRow("Sessions", detail.sessions.toString(), null)
        }
        SecHead("Sessions")
        if (detail.rows.isEmpty()) {
            Text("No sessions yet.", style = TempoType.body, color = c.muted)
        } else {
            val history = liftHistory(p, exerciseId)
            detail.rows.forEachIndexed { index, row ->
                val hi = p.history.indexOf(row.h)
                val day = LocalDate.parse(row.date).format(DateTimeFormatter.ofPattern("EEE d MMM", locale))
                Row(
                    Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = 56.dp)
                        .press(
                            onClick = {
                                fixDraft = fixDraft?.takeIf { it.hi == hi } ?: fixDraft
                                tempo.sheets.open { LiftFixSheetContent(exerciseId, hi, fixDraft) }
                            },
                            label = day,
                        )
                        .padding(vertical = 6.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column {
                        Text(day, style = TempoType.bodyStrong, color = c.text)
                        Text(fmtSets(exerciseId, row.sets, catalog), style = TempoType.small, color = c.muted)
                    }
                    TIcon("chevron", tint = c.muted, size = 18.dp)
                }
            }
        }
        Box(Modifier.padding(bottom = 40.dp))
    }
}

@Composable
private fun PrRow(label: String, value: String, sub: String?) {
    val c = LocalTempoColors.current
    Row(
        Modifier.fillMaxWidth().padding(vertical = 10.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Bottom,
    ) {
        Text(label, style = TempoType.body, color = c.text2)
        Row(verticalAlignment = Alignment.Bottom) {
            Text(value, style = TempoType.section.copy(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = TempoType.section.fontSize * 0.86f), color = c.text)
            if (sub != null) {
                Text(sub, style = TempoType.small, color = c.muted, modifier = Modifier.padding(start = 4.dp))
            }
        }
    }
}

private fun bestSetValue(ex: com.clupai.tempo.data.Exercise, t: com.clupai.tempo.data.LiftSet): String = when {
    ex.base > 0 -> "${number(t.w)} kg"
    ex.hold -> "${t.r} s"
    else -> "${t.r} reps"
}