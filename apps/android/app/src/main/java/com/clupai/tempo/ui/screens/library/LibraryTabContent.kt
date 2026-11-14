package com.clupai.tempo.ui.screens.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.Exercise
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.MUSCLES
import com.clupai.tempo.domain.exerciseCatalog
import com.clupai.tempo.domain.kitFilterOn
import com.clupai.tempo.domain.kitOf
import com.clupai.tempo.domain.libFilteredList
import com.clupai.tempo.ui.bleed
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TChip
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType

@Composable
internal fun LibraryTabBody() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val haptic = rememberHaptic()
    var query by rememberSaveable { mutableStateOf("") }
    var filter by rememberSaveable { mutableStateOf("All") }
    var kitOnly by rememberSaveable { mutableStateOf(true) }
    val catalog = exerciseCatalog(state.custom)
    val kit = kitOf(p)
    val list = libFilteredList(p, state.custom, filter, query, kitFilterOn(kitOnly))
    val unkit = exerciseCatalog(state.custom).filter {
        (filter == "All" || it.muscle == filter) && (query.trim().isEmpty() || it.name.lowercase().contains(query.trim().lowercase()))
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        TabScrollColumn {
            TempoTopBar("Library", "${catalog.size} exercises, drawn in one house style")
            LibrarySearch(query, onQuery = { query = it })
            LibraryChips(
                kit = kit,
                kitOnly = kitFilterOn(kitOnly),
                onKitToggle = {
                    kitOnly = !kitOnly
                    haptic(false)
                },
                filter = filter,
                onFilter = {
                    filter = it
                    haptic(false)
                },
            )
            LibraryGrid(
                list = list,
                query = query.trim(),
                kit = kit,
                kitFiltered = kitFilterOn(kitOnly),
                unkitCount = unkit.size,
                onExercise = { tempo.sheets.open { ExerciseSheetContent(it) } },
            )
            GhostButton(
                text = "Add your own",
                icon = "plus",
                onClick = { tempo.sheets.open { LibNewSheetContent() } },
                modifier = Modifier.padding(top = 20.dp),
            )
        }
    }
}

@Composable
private fun LibrarySearch(query: String, onQuery: (String) -> Unit) {
    val c = LocalTempoColors.current
    Row(
        Modifier
            .fillMaxWidth()
            .height(54.dp)
            .clip(Shapes.pill)
            .background(c.surface)
            .padding(horizontal = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        TIcon("search", tint = c.muted, size = 22.dp)
        BasicTextField(
            value = query,
            onValueChange = onQuery,
            modifier = Modifier.weight(1f).semantics { contentDescription = "Search exercises" },
            textStyle = TempoType.body.copy(color = c.text),
            singleLine = true,
            cursorBrush = SolidColor(c.accent),
            decorationBox = { inner ->
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterStart) {
                    if (query.isEmpty()) {
                        Text("Search exercises", style = TempoType.body, color = c.muted)
                    }
                    inner()
                }
            },
        )
    }
}

@Composable
private fun LibraryChips(kit: List<String>, kitOnly: Boolean, onKitToggle: () -> Unit, filter: String, onFilter: (String) -> Unit) {
    val c = LocalTempoColors.current
    LazyRow(
        contentPadding = PaddingValues(horizontal = Dimens.gutter),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 14.dp, bottom = 28.dp)
            .bleed(Dimens.gutter),
    ) {
        if (!kit.contains("Full gym")) {
            item {
                Row(
                    Modifier
                        .defaultMinSize(minHeight = Dimens.tap)
                        .clip(Shapes.pill)
                        .background(if (kitOnly) c.text else c.surface)
                        .press(onClick = onKitToggle)
                        .padding(horizontal = 17.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    TIcon("check", tint = if (kitOnly) c.bg else c.text2, size = 18.dp)
                    Text("Fits my kit", style = TempoType.bodyStrong, color = if (kitOnly) c.bg else c.text2)
                }
            }
        }
        items(MUSCLES) { muscle ->
            TChip(muscle, selected = filter == muscle, onClick = { onFilter(muscle) })
        }
    }
}

@Composable
private fun LibraryGrid(
    list: List<Exercise>,
    query: String,
    kit: List<String>,
    kitFiltered: Boolean,
    unkitCount: Int,
    onExercise: (String) -> Unit,
) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    if (list.isEmpty()) {
        val msg = when {
            !kit.contains("Full gym") && kitFiltered && unkitCount > 0 ->
                "Nothing here fits your kit. Turn off Fits my kit to see all."
            query.isNotEmpty() -> "Nothing matches \"$query\". Try a shorter word or another muscle group."
            else -> "Nothing matches. Try a shorter word or another muscle group."
        }
        Text(msg, style = TempoType.body, color = c.muted, modifier = Modifier.padding(vertical = 24.dp))
        return
    }
    val drawn = list.filter { it.img != null }
    val bare = list.filter { it.img == null }
    drawn.chunked(2).forEachIndexed { rowIndex, row ->
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            for ((colIndex, ex) in row.withIndex()) {
                val index = rowIndex * 2 + colIndex
                val alpha by animateFloatAsState(1f, tween(if (calm) Motion.CALM_MS else Motion.SLOW + index.coerceAtMost(8) * 35, easing = Motion.easeOut), label = "rise")
                Box(Modifier.weight(1f).graphicsLayer { this.alpha = alpha }) {
                    ExerciseCard(ex, onExercise)
                }
            }
            if (row.size == 1) {
                Box(Modifier.weight(1f))
            }
        }
        if (rowIndex < drawn.chunked(2).size - 1 || bare.isNotEmpty()) {
            Box(Modifier.height(28.dp))
        }
    }
    if (bare.isNotEmpty()) {
        Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("Waiting for a drawing", style = TempoType.bodyStrong, color = c.text)
            Text("Tempo draws each one once, in the house style.", style = TempoType.small, color = c.muted, modifier = Modifier.padding(bottom = 10.dp))
            for (ex in bare) {
                BareExerciseRow(ex, onExercise)
            }
        }
    }
}

@Composable
private fun ExerciseCard(ex: Exercise, onExercise: (String) -> Unit, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Column(modifier.press(onClick = { onExercise(ex.id) }).then(modifier)) {
        Box(
            Modifier
                .fillMaxWidth()
                .aspectRatio(4f / 5f)
                .clip(Shapes.lg)
                .background(c.surface),
            contentAlignment = Alignment.Center,
        ) {
            artName(ex.img)?.let { Art(it, modifier = Modifier.fillMaxSize().padding(8.dp)) }
        }
        Text(ex.name, style = TempoType.bodyStrong, color = c.text, modifier = Modifier.padding(top = 12.dp))
        Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 3.dp))
    }
}

@Composable
private fun BareExerciseRow(ex: Exercise, onExercise: (String) -> Unit) {
    val c = LocalTempoColors.current
    Row(
        Modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 60.dp)
            .press(onClick = { onExercise(ex.id) })
            .padding(vertical = 8.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column {
            Text(ex.name, style = TempoType.bodyStrong, color = c.text)
            Text("${ex.muscle}, ${ex.equip.lowercase()}", style = TempoType.small, color = c.muted)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            TIcon("wand", tint = c.muted, size = 18.dp)
            Text("Draw", style = TempoType.small, color = c.muted)
        }
    }
}