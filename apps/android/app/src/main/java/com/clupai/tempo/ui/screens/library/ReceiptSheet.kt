package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.receiptCopy
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.util.Locale

@Composable
internal fun ReceiptSheetContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val copy = receiptCopy(p, LocalDate.now(), Locale.getDefault())
    val c = LocalTempoColors.current
    Column {
        Column(
            Modifier
                .fillMaxWidth()
                .clip(Shapes.xl)
                .background(c.surface)
                .padding(horizontal = 24.dp, vertical = 28.dp),
        ) {
            Text(copy.eyebrow, style = TempoType.small.copy(fontWeight = FontWeight.SemiBold), color = c.muted)
            Text("Your week", style = TempoType.title, color = c.text, modifier = Modifier.padding(top = 10.dp))
            ReceiptRow("Days trained", copy.days)
            ReceiptRow("Sets", copy.sets)
            ReceiptRow("Volume", copy.volume)
            ReceiptRow("Time", copy.time)
            ReceiptRow("Best", copy.best)
        }
        Text(copy.foot, style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 22.dp))
        Row(Modifier.fillMaxWidth().padding(top = 20.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            GhostButton(
                text = "Save as image",
                onClick = { tempo.toasts.show("calendar", "Not in the prototype", "The app will save this card as an image.") },
                modifier = Modifier.weight(1f),
            )
            TButton(text = "Done", onClick = { tempo.sheets.close() }, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
private fun ReceiptRow(label: String, value: String) {
    val c = LocalTempoColors.current
    Row(Modifier.fillMaxWidth().padding(vertical = 10.dp), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, style = TempoType.body, color = c.text2)
        Text(value, style = TempoType.bodyStrong, color = c.text)
    }
}