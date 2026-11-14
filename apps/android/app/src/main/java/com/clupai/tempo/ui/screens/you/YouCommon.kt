package com.clupai.tempo.ui.screens.you

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.clupai.tempo.data.AppState
import com.clupai.tempo.data.Profile
import com.clupai.tempo.data.TempoStore
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.goalLine
import com.clupai.tempo.domain.trainingSince
import com.clupai.tempo.domain.weekLine
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TChip
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.LocalTextScale
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.THEMES
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

internal fun TempoStore.patchProfile(block: (Profile) -> Profile) {
    update { s ->
        val me = s.me() ?: return@update s
        s.copy(profiles = s.profiles.map { if (it.id == me.id) block(it) else it })
    }
}

internal fun TempoStore.patchApp(block: (AppState) -> AppState) {
    update(block)
}

@Composable
internal fun YouScrollScreen(modifier: Modifier = Modifier, bigText: Boolean, content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalTextScale provides if (bigText) 1.25f else 1f) {
        Column(
            modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.gutter, vertical = 16.dp),
        ) {
            content()
        }
    }
}

@Composable
internal fun TempoLabel(text: String, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Text(
        text,
        modifier = modifier.padding(top = 28.dp, bottom = 12.dp),
        style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.SemiBold, fontSize = 14.sp, lineHeight = 18.sp),
        color = c.text2,
    )
}

@Composable
internal fun SheetTitle(text: String) {
    Text(text, style = TempoType.title, color = LocalTempoColors.current.text, modifier = Modifier.padding(bottom = 6.dp))
}

@Composable
internal fun SheetMeta(text: String, modifier: Modifier = Modifier) {
    Text(text, style = TempoType.body, color = LocalTempoColors.current.muted, modifier = modifier)
}

@Composable
internal fun ProfileAvatar(p: Profile, large: Boolean = false) {
    val c = LocalTempoColors.current
    val size = if (large) 64.dp else 52.dp
  val art = when (p.avatar) {
        "avatar-woman" -> "avatar_woman"
        "avatar-man" -> "avatar_man"
        "avatar-nb" -> "avatar_nb"
        "avatar-older" -> "avatar_older"
        else -> null
    }
    Box(
        Modifier.size(size).clip(Shapes.md).background(c.surface2),
        contentAlignment = Alignment.Center,
    ) {
        if (art != null) {
            Art(art, modifier = Modifier.size(size))
        } else {
            Text(
                p.name.take(1).uppercase(),
                style = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = if (large) 28.sp else 22.sp),
                color = c.text,
            )
        }
    }
}

@Composable
internal fun ExerciseThumb(img: String?, muscle: String, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    val icon = when (muscle) {
        "Legs", "Back", "Chest", "Shoulders", "Glutes" -> "body"
        "Core" -> "target"
        else -> "dumbbell"
    }
    Box(
        modifier.size(44.dp).clip(Shapes.sm).background(c.surface2),
        contentAlignment = Alignment.Center,
    ) {
        if (img != null) {
            Art(img.replace('-', '_'), modifier = Modifier.size(40.dp))
        } else {
            TIcon(icon, tint = c.text, size = 20.dp)
        }
    }
}

@Composable
internal fun LRowPic(icon: String, content: @Composable () -> Unit = {}) {
    val c = LocalTempoColors.current
    Box(Modifier.size(52.dp).clip(Shapes.md).background(c.surface2), contentAlignment = Alignment.Center) {
        TIcon(icon, tint = c.text, size = 22.dp)
        content()
    }
}

@Composable
internal fun IconListRow(
    onClick: () -> Unit,
    icon: String,
    title: String,
    subtitle: String,
    modifier: Modifier = Modifier,
    titleColor: Color = LocalTempoColors.current.text,
    trailing: @Composable (() -> Unit)? = null,
) {
    val c = LocalTempoColors.current
  Row(
        modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 56.dp)
            .press(onClick, label = "$title, $subtitle"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        LRowPic(icon)
        Column(Modifier.weight(1f)) {
            Text(title, style = TempoType.bodyStrong, color = titleColor, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(subtitle, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp, lineHeight = 19.sp), color = c.muted)
        }
        trailing?.invoke() ?: TIcon("chevron", tint = c.muted, size = 20.dp)
    }
}

@Composable
internal fun PlainListRow(
    onClick: () -> Unit,
    title: String,
    subtitle: String,
    modifier: Modifier = Modifier,
    onBadge: String? = null,
) {
    val c = LocalTempoColors.current
    Row(
        modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 56.dp)
            .press(onClick, label = title),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Column(Modifier.weight(1f).padding(end = 14.dp)) {
            Text(title, style = TempoType.bodyStrong, color = c.text)
            Text(subtitle, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp), color = c.muted)
        }
        if (onBadge != null) {
            Text(onBadge, style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.SemiBold, fontSize = 13.sp), color = c.accent)
        } else {
            TIcon("chevron", tint = c.muted, size = 20.dp)
        }
    }
}

@Composable
internal fun GoalBlock(p: Profile, today: LocalDate, line: String) {
    val c = LocalTempoColors.current
    val goal = goalLine(p, line, today)
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            repeat(goal.target) { i ->
                Box(
                    Modifier
                        .width(22.dp)
                        .height(44.dp)
                        .clip(Shapes.pill)
                        .background(if (i < goal.done) c.accent else c.surface2),
                )
            }
        }
        Column {
            Text(goal.head, style = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = 19.sp, lineHeight = 22.sp), color = c.text)
            if (!goal.sub.isNullOrEmpty()) {
                Text(goal.sub, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp), color = c.muted, modifier = Modifier.padding(top = 3.dp))
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun OptRow(content: @Composable () -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        content()
    }
}

@Composable
internal fun OptChip(text: String, selected: Boolean, onClick: () -> Unit, label: String = text) {
    TChip(text, selected, onClick, Modifier.defaultMinSize(minWidth = 44.dp))
}

@Composable
internal fun ThemeTiles(selected: String, onPick: (String) -> Unit) {
    val haptic = rememberHaptic()
    val scroll = rememberScrollState()
    Row(
        Modifier
            .fillMaxWidth()
            .horizontalScroll(scroll)
            .padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        for (theme in THEMES) {
            val on = theme.id == selected
            val c = theme.colors
            Column(
                Modifier
                    .width(96.dp)
                    .height(116.dp)
                    .clip(Shapes.md)
                    .background(c.bg)
                    .then(
                        if (on) {
                            Modifier.border(2.dp, LocalTempoColors.current.text, Shapes.md)
                        } else {
                            Modifier
                        },
                    )
                    .press(onClick = {
                        haptic(false)
                        onPick(theme.id)
                    }, label = "${theme.name}, ${theme.note}"),
                verticalArrangement = Arrangement.SpaceBetween,
            ) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(Modifier.size(30.dp).clip(CircleShape).background(c.accent))
                    Text(theme.name, style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.SemiBold, fontSize = 15.sp), color = c.text)
                    Text(theme.note, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 12.sp, lineHeight = 14.sp), color = c.text.copy(alpha = 0.7f))
                }
            }
        }
    }
}

@Composable
internal fun SettingToggle(title: String, subtitle: String, checked: Boolean, onToggle: () -> Unit, label: String) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val track by animateColorAsState(if (checked) c.accent else c.surface3, tween(if (calm) Motion.CALM_MS else Motion.BASE), label = "track")
    val thumbX by animateDpAsState(if (checked) 22.dp else 0.dp, tween(if (calm) Motion.CALM_MS else Motion.BASE, easing = Motion.easeOut), label = "thumb")
    Row(Modifier.fillMaxWidth().padding(vertical = 12.dp), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f).padding(end = 16.dp)) {
            Text(title, style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Medium, fontSize = 16.sp), color = c.text)
            Text(subtitle, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp), color = c.muted)
        }
        Box(
            Modifier
                .size(width = 54.dp, height = 32.dp)
                .clip(Shapes.pill)
                .background(track)
                .press(onClick = onToggle, role = Role.Switch, label = label),
            contentAlignment = Alignment.CenterStart,
        ) {
            Box(
                Modifier
                    .padding(4.dp)
                    .offset(x = thumbX)
                    .size(24.dp)
                    .clip(CircleShape)
                    .background(if (checked) c.onAccent else c.text),
            )
        }
    }
}

@Composable
internal fun PlanInput(value: String, onValue: (String) -> Unit, label: String) {
    val c = LocalTempoColors.current
    BasicTextField(
        value,
        onValueChange = onValue,
        modifier = Modifier
            .fillMaxWidth()
            .height(58.dp)
            .clip(Shapes.md)
            .background(c.surface2)
            .padding(horizontal = 18.dp),
        textStyle = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Medium, fontSize = 18.sp, color = c.text),
        singleLine = true,
        cursorBrush = SolidColor(c.accent),
        decorationBox = { inner ->
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterStart) {
                inner()
            }
        },
    )
}

@Composable
internal fun PlanScreenTop(title: String, subtitle: String? = null, onBack: () -> Unit, backLabel: String = "Back") {
    TIconButton("back", backLabel, onBack, Modifier.padding(bottom = 16.dp))
    Text(title, style = TempoType.title, color = LocalTempoColors.current.text)
    if (subtitle != null) {
        Text(subtitle, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 15.sp), color = LocalTempoColors.current.muted, modifier = Modifier.padding(top = 12.dp))
    }
}

@Composable
internal fun YouTopBar(p: Profile) {
    val c = LocalTempoColors.current
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.Top) {
        Text("Tempo", style = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = 18.sp), color = c.muted)
        Spacer(Modifier.weight(1f))
    }
    Text(p.name, style = TempoType.title, color = c.text, modifier = Modifier.padding(top = 8.dp))
    Text(trainingSince(p), style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 15.sp), color = c.muted, modifier = Modifier.padding(top = 12.dp))
}

@Composable
internal fun WeekGoalLine(p: Profile, today: LocalDate) {
    GoalBlock(p, today, weekLine(p, today))
}

@Composable
internal fun DangerText(text: String) {
    Text(text, style = TempoType.bodyStrong, color = LocalTempoColors.current.danger)
}

@Composable
internal fun AdjRow(title: String, subtitle: String, strikethrough: Boolean = false) {
    val c = LocalTempoColors.current
    Column(Modifier.fillMaxWidth().padding(vertical = 12.dp)) {
        Text(
            title,
            style = TempoType.bodyStrong,
            color = if (strikethrough) c.muted else c.text,
            textDecoration = if (strikethrough) TextDecoration.LineThrough else null,
        )
        Text(subtitle, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp), color = c.muted, modifier = Modifier.padding(top = 4.dp))
    }
}

@Composable
internal fun SheetDone(onClick: () -> Unit) {
    TButton("Done", onClick, Modifier.fillMaxWidth().padding(top = 20.dp))
}