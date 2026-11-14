package com.clupai.tempo.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.TempoType

/** Stand-in for a screen a later piece builds. Delete once every screen is real. */
@Composable
internal fun Placeholder(title: String, note: String, vararg actions: Pair<String, () -> Unit>) {
    val c = LocalTempoColors.current
    Column(
        Modifier.fillMaxSize().safeDrawingPadding().padding(Dimens.gutter),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text(title, style = TempoType.title, color = c.text)
        Text(note, style = TempoType.body, color = c.text2)
        for ((label, act) in actions) {
            TButton(text = label, onClick = act)
        }
    }
}
