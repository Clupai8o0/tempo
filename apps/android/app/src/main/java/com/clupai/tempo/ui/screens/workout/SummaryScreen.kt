package com.clupai.tempo.ui.screens.workout

import androidx.compose.foundation.layout.FlowRow
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.clupai.tempo.data.Summary
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.completeSummary
import com.clupai.tempo.domain.fmtK
import com.clupai.tempo.domain.heroExercise
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.sessionPlan
import com.clupai.tempo.domain.setSummaryFeel
import com.clupai.tempo.domain.summaryNextFromWorkout
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.Tab
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import kotlin.math.roundToInt
import kotlin.random.Random

@Composable
fun SummaryScreenContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val summary = state.summary
    val p = state.me()
    val today = rememberToday()
    val haptic = rememberHaptic()
    val calm = LocalCalm.current
    if (summary == null || p == null) {
        LaunchedEffect(Unit) { tempo.nav.leave(Screen.Summary) }
        return
    }
    WorkoutScale(state.bigText) {
        val catalog = com.clupai.tempo.domain.exerciseMap(state.custom)
        val hero = heroExercise(p, today, catalog)
        val c = LocalTempoColors.current
        val anim = remember { Animatable(0f) }
        LaunchedEffect(summary) {
            haptic(true)
            delayHaptic(haptic)
            anim.animateTo(summary.heroNum.toFloat(), tween(if (calm) Motion.CALM_MS else 900, easing = Motion.easeOut))
        }
        Box(Modifier.fillMaxSize().statusBarsPadding()) {
            artKey(hero.img)?.let { key ->
                Art(
                    key,
                    Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 40.dp, y = 36.dp)
                        .fillMaxWidth(0.86f)
                        .height(400.dp),
                    scale = ContentScale.Fit,
                )
            }
            ConfettiLayer(summary.prs > 0 || summary.milestones.isNotEmpty())
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = Dimens.gutter)
                    .padding(bottom = 32.dp),
            ) {
                Text("${sessionPlan(p, today).name},\ndone.", style = TempoType.hero, color = c.text, modifier = Modifier.fillMaxWidth(0.62f).padding(top = 76.dp))
                Text(
                    formatHero(anim.value, summary),
                    // Prototype `.big`: 600 108px/0.86 display, -0.035em, tabular numbers.
                    style = TempoType.hero.copy(
                        fontSize = 108.sp,
                        lineHeight = 93.sp,
                        letterSpacing = (-0.035).em,
                        fontFeatureSettings = "tnum",
                    ),
                    color = c.accent,
                    modifier = Modifier.padding(top = 112.dp),
                )
                val unitLine = buildString {
                    append(summary.heroUnit)
                    if (summary.heroNote.isNotEmpty()) {
                        append(". ")
                        append(summary.heroNote)
                        append(".")
                    }
                }
                Text(unitLine, style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 10.dp))
                SummaryStats(summary)
                WeekUnlock(summary)
                Text("How did it feel?", style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 24.dp))
                FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf("Easy", "Good", "Hard").forEach { feel ->
                        OptChoice(feel, summary.feel == feel) {
                            tempo.store.update { setSummaryFeel(it, feel) }
                        }
                    }
                }
                TCardLike {
                    Text("Next time", style = TempoType.section, color = c.text)
                    Text(summaryNextFromWorkout(summary, catalog), style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 8.dp))
                }
                if (summary.prs > 0) {
                    UnlockRow("bolt", "${summary.prs} new personal best${if (summary.prs == 1) "" else "s"}", "Saved to Progress")
                }
                summary.milestones.forEach { m ->
                    UnlockRow(m.icon, "Milestone: ${m.name}", m.how)
                }
                val done = {
                    tempo.store.update { completeSummary(it, today) }
                    tempo.nav.tab = Tab.Home
                    tempo.nav.reset(Screen.Tabs, NavKind.Back)
                }
                // The prototype keeps you here until Done, so phone Back saves the feel and next-time bump the same way.
                BackHandler(enabled = tempo.nav.current == Screen.Summary) { done() }
                TButton("Done", done, Modifier.fillMaxWidth().padding(top = 36.dp))
            }
        }
    }
}

private suspend fun delayHaptic(haptic: (Boolean) -> Unit) {
    kotlinx.coroutines.delay(50)
    haptic(true)
    kotlinx.coroutines.delay(50)
    haptic(false)
    kotlinx.coroutines.delay(50)
    haptic(true)
}

private fun formatHero(value: Float, s: Summary): String =
    if (s.heroIsVolume) fmtK(value.roundToInt().toDouble()) else {
        val rounded = (value * 2).roundToInt() / 2f
        if (rounded % 1f == 0f) rounded.toInt().toString() else number(rounded.toDouble())
    }

@Composable
private fun SummaryStats(s: Summary) {
    val c = LocalTempoColors.current
    Row(Modifier.padding(top = 40.dp, bottom = 16.dp), horizontalArrangement = Arrangement.spacedBy(36.dp)) {
        StatCell("Time", "${s.mins}", "min")
        StatCell("Sets", s.sets.toString(), null)
        StatCell(
            if (s.heroIsVolume) "Reps" else "Volume",
            if (s.heroIsVolume) s.reps.toString() else fmtK(s.volume),
            if (s.heroIsVolume) null else "kg",
        )
    }
}

@Composable
private fun StatCell(label: String, value: String, unit: String?) {
    val c = LocalTempoColors.current
    Column {
        Text(label, style = TempoType.small, color = c.muted)
        Row(verticalAlignment = Alignment.Bottom) {
            Text(value, style = TempoType.title, color = c.text)
            if (unit != null) {
                Text(unit, style = TempoType.small, color = c.muted, modifier = Modifier.padding(start = 3.dp, bottom = 4.dp))
            }
        }
    }
}

@Composable
private fun WeekUnlock(s: Summary) {
    if (s.weekDone >= s.weekGoal) {
        UnlockRow("calendar", "Week goal hit", "${s.weekDone} of ${s.weekGoal} this week")
    } else {
        UnlockRow(
            "calendar",
            "${s.weekDone} of ${s.weekGoal} this week",
            "${s.weekGoal - s.weekDone} more by Sunday meets your week goal.",
        )
    }
}

@Composable
private fun UnlockRow(icon: String, title: String, sub: String) {
    val c = LocalTempoColors.current
    Row(Modifier.fillMaxWidth().padding(top = 20.dp), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(52.dp).clip(Shapes.pill).background(c.surface2), contentAlignment = Alignment.Center) {
            TIcon(icon, tint = c.accent, size = 24.dp)
        }
        Column {
            Text(title, style = TempoType.bodyStrong, color = c.text)
            Text(sub, style = TempoType.small, color = c.muted)
        }
    }
}

@Composable
private fun TCardLike(content: @Composable () -> Unit) {
    val c = LocalTempoColors.current
    Column(Modifier.fillMaxWidth().padding(top = 28.dp).clip(Shapes.xl).background(c.surface).padding(horizontal = 22.dp, vertical = 20.dp)) {
        content()
    }
}

@Composable
private fun ConfettiLayer(heavy: Boolean) {
    val calm = LocalCalm.current
    if (calm) {
        return
    }
    val count = if (heavy) 24 else 12
    val seeds = remember { List(count) { Random.nextFloat() } }
    LaunchedEffect(heavy) {
        kotlinx.coroutines.delay(500)
    }
    Box(Modifier.fillMaxSize()) {
        seeds.forEachIndexed { i, seed ->
            val c = LocalTempoColors.current
            Box(
                Modifier
                    .size(6.dp)
                    .offset(x = (seed * 280).dp, y = (i * 14).dp)
                    .graphicsLayer { rotationZ = seed * 360f }
                    .background(if (i % 2 == 0) c.accent else c.accent2),
            )
        }
    }
}