package com.clupai.tempo.ui.screens.workout

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.Profile
import com.clupai.tempo.domain.addDays
import com.clupai.tempo.domain.goalLine
import com.clupai.tempo.domain.weekStart
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.LocalTextScale
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

fun artKey(img: String?): String? = img?.replace('-', '_')

@Composable
fun WorkoutScale(bigText: Boolean, content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalTextScale provides if (bigText) 1.25f else 1f, content = content)
}

@Composable
fun HomeTopBar(greetingLine: String, name: String, dateSub: String, onYou: () -> Unit, profile: Profile) {
    val c = LocalTempoColors.current
  Column(Modifier.fillMaxWidth().padding(bottom = 28.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                TIcon("dumbbell", tint = c.accent, size = 26.dp)
                Text("Tempo", style = TempoType.section, color = c.text)
            }
            Box(
                Modifier.size(Dimens.tap).clip(Shapes.pill).background(c.surface2).press(onClick = onYou, label = "You"),
                contentAlignment = Alignment.Center,
            ) {
                Text(profile.name.take(1).uppercase(), style = TempoType.bodyStrong, color = c.text)
            }
        }
        Spacer(Modifier.height(22.dp))
        Text("$greetingLine,\n$name", style = TempoType.hero, color = c.text)
        Text(dateSub, style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 12.dp))
    }
}

@Composable
fun GoalCard(profile: Profile, today: LocalDate, line: String?, onClick: (() -> Unit)? = null) {
    val c = LocalTempoColors.current
    val g = goalLine(profile, line, today)
    val mod = if (onClick != null) Modifier.press(onClick, label = "Week goal") else Modifier
    Row(mod.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            repeat(g.target) { i ->
                Box(
                    Modifier.width(22.dp).height(44.dp).clip(Shapes.pill)
                        .background(if (i < g.done) c.accent else c.surface2),
                )
            }
        }
        Column(Modifier.weight(1f)) {
            Text(g.head, style = TempoType.section, color = c.text)
            if (g.sub != null) {
                Text(g.sub, style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 3.dp))
            }
        }
    }
}

@Composable
fun WeekTrainingStrip(profile: Profile, today: LocalDate) {
    val c = LocalTempoColors.current
    val days = profile.history.map { it.date }.toSet()
    val ws = weekStart(today.toString())
    val letters = listOf("M", "T", "W", "T", "F", "S", "S")
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        letters.forEachIndexed { i, d ->
            val key = addDays(ws, i)
            val on = key in days
            val isToday = key == today.toString()
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.weight(1f)) {
                Text(
                    d,
                    style = TempoType.small,
                    color = if (isToday) c.text else c.muted,
                    textAlign = TextAlign.Center,
                )
                Box(
                    Modifier.fillMaxWidth().height(40.dp).clip(RoundedCornerShape(12.dp))
                        .background(
                            when {
                                on && isToday -> c.accent
                                on -> c.text
                                else -> c.surface
                            },
                        ),
                )
            }
        }
    }
}

@Composable
fun LinkText(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Text(
        text,
        style = TempoType.bodyStrong,
        color = c.accent,
        modifier = modifier.defaultMinSize(minHeight = Dimens.tap).press(onClick, label = text).padding(vertical = 4.dp),
    )
}

@Composable
fun SectionHead(title: String, trailing: @Composable (() -> Unit)? = null) {
    val c = LocalTempoColors.current
    Row(
        Modifier.fillMaxWidth().padding(top = 44.dp, bottom = 18.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Bottom,
    ) {
        Text(title, style = TempoType.section, color = c.text)
        trailing?.invoke()
    }
}

@Composable
fun OptChoice(text: String, selected: Boolean, onClick: () -> Unit) {
    val c = LocalTempoColors.current
    Box(
        Modifier.defaultMinSize(minHeight = Dimens.tap).clip(Shapes.pill)
            .background(if (selected) c.text else c.surface2)
            .press(onClick, role = Role.RadioButton, label = text)
            .padding(horizontal = 17.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, style = TempoType.body, color = if (selected) c.bg else c.text2)
    }
}

@Composable
fun ExerciseThumb(img: String?, muscleIcon: String = "body", modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Box(
        modifier.clip(Shapes.md).background(c.surface2),
        contentAlignment = Alignment.Center,
    ) {
        val key = artKey(img)
        if (key != null) {
            Art(key, Modifier.fillMaxSize().graphicsLayer { scaleX = 2.1f; scaleY = 2.1f })
        } else {
            TIcon(muscleIcon, tint = c.muted, size = 22.dp)
        }
    }
}

@Composable
fun ListRow(
    title: String,
    subtitle: @Composable () -> Unit,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    img: String? = null,
    muscleIcon: String = "body",
    trailing: @Composable (() -> Unit)? = { TIcon("chevron", tint = LocalTempoColors.current.muted, size = 18.dp) },
) {
    val c = LocalTempoColors.current
    Row(
        modifier.fillMaxWidth().defaultMinSize(minHeight = 56.dp).clip(Shapes.md).press(onClick, label = title).padding(vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        ExerciseThumb(img, muscleIcon, Modifier.size(52.dp))
        Column(Modifier.weight(1f)) {
            Text(title, style = TempoType.bodyStrong, color = c.text)
            subtitle()
        }
        trailing?.invoke()
    }
}

fun formatTopDate(today: LocalDate, locale: Locale = Locale.getDefault()): String =
    today.format(DateTimeFormatter.ofPattern("EEEE, d MMMM", locale))

@Composable
fun HintPulse(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val calm = LocalCalm.current
    if (calm) {
        Box(modifier, content = { content() })
        return
    }
    val transition = rememberInfiniteTransition(label = "hold")
    val alpha by transition.animateFloat(
        1f,
        0.55f,
        infiniteRepeatable(tween(1200), RepeatMode.Reverse),
        label = "pulse",
    )
    Box(modifier.graphicsLayer { this.alpha = alpha }, content = { content() })
}

@Composable
fun StrikethroughTarget(text: String) {
    Text(text, style = TempoType.body, color = LocalTempoColors.current.muted, textDecoration = TextDecoration.LineThrough)
}