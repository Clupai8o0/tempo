package com.clupai.tempo.ui.screens.library

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.domain.ISO_LETTER
import com.clupai.tempo.domain.LiftChart
import com.clupai.tempo.domain.MuscleProgress
import com.clupai.tempo.domain.TrainingCalendar
import com.clupai.tempo.domain.WeeklyVolume
import com.clupai.tempo.domain.fmtK
import com.clupai.tempo.domain.number
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType

@Composable
internal fun VolumeChart(weekly: WeeklyVolume) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val maxH = 124.dp
    Column(Modifier.fillMaxWidth().semantics { contentDescription = "Weekly volume for the last 8 weeks" }) {
        Box(Modifier.fillMaxWidth().height(150.dp)) {
            Row(
                Modifier.fillMaxWidth().height(126.dp).align(Alignment.BottomCenter),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.Bottom,
            ) {
                weekly.weeks.forEachIndexed { i, week ->
                    val fraction = if (week.height <= 0) 0f else (week.height / 124.0).toFloat().coerceIn(0.05f, 1f)
                    val animated by animateFloatAsState(
                        fraction,
                        tween(if (calm) Motion.CALM_MS else 520 + i * 35, easing = Motion.easeOut),
                        label = "bar",
                    )
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.weight(1f)) {
                        if (week.showValue) {
                            Text(fmtK(week.vol), style = TempoType.small.copy(fontWeight = FontWeight.SemiBold), color = c.text)
                        } else {
                            Box(Modifier.height(16.dp))
                        }
                        Box(
                            Modifier
                                .fillMaxWidth()
                                .height(maxH * animated)
                                .clip(Shapes.sm)
                                .background(if (week.now) c.accent else c.text.copy(alpha = 0.3f).compositeOver(c.bg)),
                        )
                    }
                }
            }
            Box(Modifier.fillMaxWidth().height(1.dp).align(Alignment.BottomCenter).background(c.surface3))
        }
        Row(Modifier.fillMaxWidth().padding(top = 18.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            weekly.weeks.forEach { week ->
                Text(
                    week.label,
                    style = TempoType.small,
                    color = c.muted,
                    modifier = Modifier.weight(1f),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                )
            }
        }
    }
}

@Composable
internal fun VolumeChartEmpty() {
    val c = LocalTempoColors.current
    Row(
        Modifier
            .fillMaxWidth()
            .height(150.dp)
            .padding(top = 18.dp)
            .semantics { contentDescription = "Empty volume chart" },
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.Bottom,
    ) {
        repeat(8) {
            Box(Modifier.weight(1f).height(8.dp).clip(Shapes.sm).background(c.surface))
        }
    }
}

@Composable
internal fun TrainingHeat(calendar: TrainingCalendar) {
    val c = LocalTempoColors.current
    val lite = c.accent.copy(alpha = 0.45f).compositeOver(c.bg)
    Column(Modifier.fillMaxWidth()) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (d in ISO_LETTER) {
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    Text(d, style = TempoType.small, color = c.muted)
                }
            }
        }
        Box(Modifier.height(8.dp))
        for (week in calendar.cells.chunked(7)) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (cell in week) {
                    val bg = when {
                        !cell.on -> c.surface
                        cell.lite -> lite
                        else -> c.accent
                    }
                    val alpha = if (cell.future) 0.45f else 1f
                    Box(
                        Modifier
                            .weight(1f)
                            .height(26.dp)
                            .clip(Shapes.sm)
                            .background(bg.copy(alpha = alpha))
                            .then(
                                if (cell.today) {
                                    Modifier.border(2.dp, c.text, Shapes.sm)
                                } else {
                                    Modifier
                                },
                            ),
                    )
                }
            }
            Box(Modifier.height(6.dp))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.padding(top = 14.dp)) {
            HeatKey("Light day", lite)
            HeatKey("Heavy day", c.accent)
        }
    }
}

@Composable
private fun HeatKey(label: String, color: Color) {
    val c = LocalTempoColors.current
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(12.dp).clip(Shapes.sm).background(color))
        Text(label, style = TempoType.small, color = c.muted)
    }
}

@Composable
internal fun MuscleBars(muscles: List<MuscleProgress>) {
    val c = LocalTempoColors.current
    Column(verticalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.padding(top = 8.dp)) {
        for (muscle in muscles) {
            val fill = muscle.fill.toFloatOrNull() ?: 0f
            Row(
                Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(muscle.name, style = TempoType.body.copy(fontWeight = FontWeight.Medium), color = c.text, modifier = Modifier.width(88.dp))
                Box(Modifier.weight(1f).height(8.dp).clip(Shapes.pill).background(c.surface)) {
                    Box(Modifier.fillMaxWidth(fill).fillMaxHeight().clip(Shapes.pill).background(c.text))
                }
                Text(muscle.sets.toString(), style = TempoType.body.copy(fontFamily = TempoFonts.mono), color = c.text2, modifier = Modifier.width(36.dp), textAlign = androidx.compose.ui.text.style.TextAlign.End)
            }
        }
    }
}

@Composable
internal fun LiftLineChart(chart: LiftChart) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val anim = remember(chart) { Animatable(if (calm) 1f else 0f) }
    LaunchedEffect(chart, calm) {
        if (calm) {
            anim.snapTo(1f)
        } else {
            anim.snapTo(0f)
            anim.animateTo(1f, tween(900, easing = Motion.easeOut))
        }
    }
    val animated = anim.value
    Box(Modifier.fillMaxWidth().padding(top = 24.dp).semantics { contentDescription = chart.accessibleLabel }) {
        Canvas(Modifier.fillMaxWidth().height(184.dp)) {
            val sx = size.width / chart.width
            val sy = size.height / chart.height
            val mapped = Path()
            chart.points.forEachIndexed { i, pt ->
                val x = pt.x.toFloat() * sx
                val y = pt.y.toFloat() * sy
                if (i == 0) mapped.moveTo(x, y) else mapped.lineTo(x, y)
            }
            val measure = androidx.compose.ui.graphics.PathMeasure().apply { setPath(mapped, false) }
            val length = measure.length
            val phase = length * (1f - animated)
            drawPath(
                mapped,
                c.accent,
                style = Stroke(
                    width = 3f * sx,
                    cap = StrokeCap.Round,
                    join = StrokeJoin.Round,
                    pathEffect = androidx.compose.ui.graphics.PathEffect.dashPathEffect(floatArrayOf(length, length), phase),
                ),
            )
            val end = chart.points.last()
            drawCircle(c.accent, 5f * sx, center = Offset(end.x.toFloat() * sx, end.y.toFloat() * sy))
        }
        val end = chart.points.last()
        Text(
            number(chart.values.last()),
            style = TempoType.mono.copy(fontWeight = FontWeight.SemiBold, fontSize = TempoType.mono.fontSize * 0.68f),
            color = c.text,
            modifier = Modifier.align(Alignment.TopEnd).offset(x = (-8).dp, y = (end.y / chart.height * 184).dp - 20.dp),
        )
        Text(chart.startLabel, style = TempoType.small.copy(fontFamily = TempoFonts.mono), color = c.muted, modifier = Modifier.align(Alignment.BottomStart))
        Text(chart.endLabel, style = TempoType.small.copy(fontFamily = TempoFonts.mono), color = c.muted, modifier = Modifier.align(Alignment.BottomEnd))
    }
}