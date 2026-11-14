package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.MILESTONES
import com.clupai.tempo.domain.milestoneLeft
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType

@Composable
internal fun MilestonesSheetContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    Column {
        SheetTitle("Milestones")
        SheetMeta("Firsts and keeping at it.")
        val rows = MILESTONES.chunked(2)
        for (row in rows) {
            Row(Modifier.fillMaxWidth().padding(top = 22.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                for (m in row) {
                    val got = m.id in p.milestones
                    MilestoneTile(m.id, m.name, m.icon, got, if (got) "Earned" else milestoneLeft(m, p), Modifier.weight(1f))
                }
                if (row.size == 1) {
                    Box(Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
internal fun MilestoneDetailSheetContent(id: String) {
    val state by LocalTempo.current.store.state.collectAsState()
    val p = state.me() ?: return
    val m = MILESTONES.firstOrNull { it.id == id } ?: return
    val got = id in p.milestones
    val haptic = rememberHaptic()
    if (got) {
        androidx.compose.runtime.LaunchedEffect(id) { haptic(true) }
    }
    val c = LocalTempoColors.current
    Column(horizontalAlignment = Alignment.Start) {
        Box(
            Modifier
                .size(72.dp)
                .clip(Shapes.pill)
                .background(if (got) c.accent else c.surface2),
            contentAlignment = Alignment.Center,
        ) {
            TIcon(m.icon, tint = if (got) c.onAccent else c.muted, size = 32.dp)
        }
        SheetTitle(m.name)
        Text(m.how, style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 6.dp))
        Row(
            Modifier
                .padding(top = 14.dp)
                .clip(Shapes.pill)
                .background(c.surface2)
                .padding(horizontal = 12.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TIcon(if (got) "check" else "lock", size = 16.dp)
            Text(if (got) "Earned" else milestoneLeft(m, p), style = TempoType.small, color = c.text)
        }
    }
}

@Composable
private fun MilestoneTile(id: String, name: String, icon: String, got: Boolean, sub: String, modifier: Modifier = Modifier) {
    val tempo = LocalTempo.current
    val c = LocalTempoColors.current
    Column(
        modifier
            .defaultMinSize(minHeight = 44.dp)
            .press(onClick = { tempo.sheets.open { MilestoneDetailSheetContent(id) } }, label = name),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(
            Modifier
                .size(56.dp)
                .clip(Shapes.pill)
                .background(if (got) c.accent else c.surface2),
            contentAlignment = Alignment.Center,
        ) {
            TIcon(icon, tint = if (got) c.onAccent else c.muted, size = 26.dp)
        }
        Text(name, style = TempoType.small.copy(fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold), color = c.text, textAlign = TextAlign.Center)
        Text(sub, style = TempoType.small, color = c.muted, textAlign = TextAlign.Center)
    }
}