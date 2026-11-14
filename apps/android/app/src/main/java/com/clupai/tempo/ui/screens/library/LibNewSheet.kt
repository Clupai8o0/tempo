package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.domain.LIB_EQUIP
import com.clupai.tempo.domain.MUSCLES
import com.clupai.tempo.domain.addCustomExercise
import com.clupai.tempo.domain.libNewCanSave
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType

@Composable
internal fun LibNewSheetContent() {
    val tempo = LocalTempo.current
    val c = LocalTempoColors.current
    var name by remember { mutableStateOf("") }
    var muscle by remember { mutableStateOf("") }
    var equip by remember { mutableStateOf("Dumbbell") }
    val canSave = libNewCanSave(name, muscle)
    Column {
        SheetTitle("New exercise")
        SheetMeta("Everyone on this phone can use it. Tempo draws it in the house style.")
        FieldLabel("Name")
        BasicTextField(
            value = name,
            onValueChange = { if (it.length <= 40) name = it },
            modifier = Modifier
                .fillMaxWidth()
                .defaultMinSize(minHeight = 52.dp)
                .clip(Shapes.md)
                .background(c.surface2)
                .padding(horizontal = 16.dp, vertical = 14.dp)
                .semantics { contentDescription = "Exercise name" },
            textStyle = TempoType.body.copy(color = c.text),
            singleLine = true,
            cursorBrush = SolidColor(c.accent),
            decorationBox = { inner ->
                Box {
                    if (name.isEmpty()) {
                        Text("Exercise name", style = TempoType.body, color = c.muted)
                    }
                    inner()
                }
            },
        )
        FieldLabel("Muscle")
        OptRow(MUSCLES.filter { it != "All" }, muscle, onPick = { muscle = it })
        FieldLabel("Equipment")
        OptRow(LIB_EQUIP, equip, onPick = { equip = it })
        TButton(
            text = "Save",
            onClick = {
                val trimmed = name.trim()
                val now = System.currentTimeMillis()
                tempo.store.update { addCustomExercise(it, trimmed, muscle, equip, now) }
                tempo.sheets.close()
                tempo.toasts.show("check", "Added $trimmed", "Tempo will draw it in the house style.")
            },
            enabled = canSave,
            modifier = Modifier.fillMaxWidth().padding(top = 28.dp),
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun OptRow(options: List<String>, selected: String, onPick: (String) -> Unit) {
    val c = LocalTempoColors.current
    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        for (opt in options) {
            val on = opt == selected
            Box(
                Modifier
                    .defaultMinSize(minHeight = Dimens.tap)
                    .clip(Shapes.pill)
                    .background(if (on) c.text else c.surface2)
                    .press(onClick = { onPick(opt) })
                    .padding(horizontal = 17.dp, vertical = 10.dp),
            ) {
                Text(opt, style = TempoType.body.copy(fontWeight = FontWeight.Medium), color = if (on) c.bg else c.text2)
            }
        }
    }
}