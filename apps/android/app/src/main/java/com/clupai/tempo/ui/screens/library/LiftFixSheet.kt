package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.FixDraft
import com.clupai.tempo.domain.adjustFixDraft
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fixSet
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.liftFixWarning
import com.clupai.tempo.domain.loadFixDraft
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.saveFixDraft
import com.clupai.tempo.domain.selectFixSet
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TChip
import com.clupai.tempo.ui.TCard
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun LiftFixSheetContent(exerciseId: String, historyIndex: Int, existing: FixDraft?) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val catalog = exerciseMap(state.custom)
    val ex = catalog[exerciseId] ?: return
    val today = LocalDate.now()
    val haptic = rememberHaptic()
    var draft by remember(historyIndex, exerciseId, p.id) {
        mutableStateOf(loadFixDraft(p, exerciseId, historyIndex, existing, catalog))
    }
    val current = draft ?: return
    val sets = p.history.getOrNull(historyIndex)?.lifts?.get(exerciseId).orEmpty()
    val logged = fmtSets(exerciseId, sets, catalog)
    val warn = liftFixWarning(p, current, catalog)
    Column {
        SheetTitle("Fix a set")
        SheetMeta("${ex.name}, ${fmtDate(p.history[historyIndex].date)}. Logged as $logged.")
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 18.dp)) {
            sets.forEachIndexed { index, _ ->
                TChip("Set ${index + 1}", selected = index == current.setIdx, onClick = {
                    draft = selectFixSet(p, current, index)
                })
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            if (ex.base > 0) {
                StepField(
                    label = "Weight",
                    value = number(current.w),
                    unit = "kg",
                    onLess = {
                        draft = adjustFixDraft(current, "w", -1, catalog)
                        haptic(false)
                    },
                    onMore = {
                        draft = adjustFixDraft(current, "w", 1, catalog)
                        haptic(false)
                    },
                    lessLabel = "Less weight",
                    moreLabel = "More weight",
                    modifier = Modifier.weight(1f),
                )
            }
            val repLabel = if (ex.hold) "Seconds" else "Reps"
            val repUnit = if (ex.hold) "s" else "reps"
            StepField(
                label = repLabel,
                value = current.r.toString(),
                unit = repUnit,
                onLess = {
                    draft = adjustFixDraft(current, "r", -1, catalog)
                    haptic(false)
                },
                onMore = {
                    draft = adjustFixDraft(current, "r", 1, catalog)
                    haptic(false)
                },
                lessLabel = "Less ${repLabel.lowercase()}",
                moreLabel = "More ${repLabel.lowercase()}",
                modifier = Modifier.weight(1f),
            )
        }
        if (warn.isNotEmpty()) {
            TCard(modifier = Modifier.fillMaxWidth().padding(top = 20.dp), color = LocalTempoColors.current.surface2) {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    TIcon("bolt", tint = LocalTempoColors.current.accent)
                    Text(warn, style = TempoType.body, color = LocalTempoColors.current.text2)
                }
            }
        }
        TButton(
            text = "Save fix",
            onClick = {
                draft?.let { saved ->
                    tempo.store.update { s ->
                        val prof = s.me() ?: return@update s
                        s.copy(profiles = s.profiles.map { if (it.id == prof.id) saveFixDraft(prof, saved, today, catalog) else it })
                    }
                    tempo.sheets.close()
                    tempo.toasts.show("check", "Set fixed", "")
                }
            },
            modifier = Modifier.fillMaxWidth().padding(top = 24.dp),
        )
        GhostButton(
            text = "Delete set",
            danger = true,
            enabled = sets.size > 1,
            onClick = {
                draft?.let { saved ->
                    tempo.store.update { s ->
                        val prof = s.me() ?: return@update s
                        s.copy(profiles = s.profiles.map { if (it.id == prof.id) fixSet(prof, exerciseId, historyIndex, saved.setIdx, null, today, catalog) else it })
                    }
                    tempo.sheets.close()
                    tempo.toasts.show("check", "Set deleted", "")
                }
            },
            modifier = Modifier.padding(top = 10.dp),
        )
    }
}

@Composable
private fun RowScope.StepField(
    label: String,
    value: String,
    unit: String,
    onLess: () -> Unit,
    onMore: () -> Unit,
    lessLabel: String,
    moreLabel: String,
    modifier: Modifier = Modifier,
) {
    val c = LocalTempoColors.current
    Column(Modifier.weight(1f).then(modifier)) {
        Text(label, style = TempoType.small.copy(fontWeight = FontWeight.SemiBold), color = c.text)
        Row(
            Modifier
                .fillMaxWidth()
                .padding(top = 8.dp)
                .heightStep()
                .clip(Shapes.md)
                .background(c.surface),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TIconButton("minus", lessLabel, onLess, Modifier)
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(value, style = TempoType.title.copy(fontSize = TempoType.title.fontSize * 0.62f), color = c.text)
                Text(unit, style = TempoType.small, color = c.muted)
            }
            TIconButton("plus", moreLabel, onMore, Modifier)
        }
    }
}

private fun Modifier.heightStep(): Modifier = this.defaultMinSize(minHeight = 58.dp)