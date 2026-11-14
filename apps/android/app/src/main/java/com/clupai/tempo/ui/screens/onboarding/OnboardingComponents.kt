package com.clupai.tempo.ui.screens.onboarding

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.clupai.tempo.domain.EX
import com.clupai.tempo.domain.PORTRAITS
import com.clupai.tempo.domain.planMinutes
import com.clupai.tempo.domain.portraitLabel
import com.clupai.tempo.domain.starterPlan
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.TChip
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.THEMES
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoIcons
import com.clupai.tempo.ui.theme.TempoTheme
import com.clupai.tempo.ui.theme.TempoType
import com.clupai.tempo.ui.theme.themeById

private val TempoLogo: ImageVector by lazy {
    ImageVector.Builder("tempo-logo", defaultWidth = 32.dp, defaultHeight = 32.dp, viewportWidth = 32f, viewportHeight = 32f)
        .addPath(
            pathData = PathParser().parsePathString("M5 16h4l3-8 4 16 4-12 2 4h5").toNodes(),
            fill = null,
            stroke = SolidColor(Color.Black),
            strokeLineWidth = 2.6f,
            strokeLineCap = StrokeCap.Round,
            strokeLineJoin = StrokeJoin.Round,
        )
        .build()
}

@Composable
fun TempoBrand(modifier: Modifier = Modifier, onAccent: Boolean = false) {
    val c = LocalTempoColors.current
    val fg = if (onAccent) c.onAccent else c.accent
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(TempoLogo, contentDescription = null, modifier = Modifier.size(26.dp), tint = fg)
        Text(
            "Tempo",
            style = TempoType.bodyStrong.copy(
                fontFamily = TempoFonts.display,
                fontSize = TempoType.bodyStrong.fontSize * 1.19f,
                letterSpacing = (-0.01).em,
            ),
            color = if (onAccent) c.onAccent else c.text,
        )
    }
}

@Composable
fun ObStepDots(step: Int) {
    val c = LocalTempoColors.current
    Row(
        Modifier.fillMaxWidth().padding(top = 4.dp, bottom = 28.dp).semantics {
            contentDescription = "Step ${step + 1} of 3"
        },
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        repeat(3) { i ->
            Box(
                Modifier
                    .weight(1f)
                    .height(4.dp)
                    .clip(Shapes.pill)
                    .background(if (i <= step) c.text else c.surface3),
            )
        }
    }
}

@Composable
fun FieldLabel(text: String) {
    val c = LocalTempoColors.current
    Text(
        text,
        style = TempoType.bodyStrong.copy(fontSize = TempoType.bodyStrong.fontSize * 0.875f),
        color = c.text2,
        modifier = Modifier.padding(top = 28.dp, bottom = 12.dp),
    )
}

@Composable
fun ObOptionChip(text: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    TChip(text, selected, onClick, modifier.defaultMinSize(minWidth = 44.dp))
}

@Composable
fun ProfileAvatar(avatar: String, name: String, modifier: Modifier = Modifier, large: Boolean = false) {
    val c = LocalTempoColors.current
    val size = if (large) 88.dp else 44.dp
  Box(
        modifier
            .size(size)
            .clip(CircleShape)
            .background(c.surface2),
        contentAlignment = Alignment.Center,
    ) {
        if (avatar == "initials") {
            Text(
                name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "?",
                style = if (large) TempoType.title else TempoType.hero,
                color = c.accent,
            )
        } else {
            val art = avatar.replace('-', '_')
            Art(
                art,
                modifier = Modifier.fillMaxWidth().aspectRatio(1f).graphicsLayer {
                    scaleX = 1.12f
                    scaleY = 1.12f
                    translationY = size.value * 0.05f
                },
            )
        }
    }
}

@Composable
fun AvatarPickerRow(avatar: String, name: String, onPick: (String) -> Unit) {
    val c = LocalTempoColors.current
    val scroll = rememberScrollState()
    Row(Modifier.horizontalScroll(scroll), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        PORTRAITS.forEachIndexed { i, id ->
            val picked = avatar == id
            Box(
                Modifier
                    .size(60.dp)
                    .clip(CircleShape)
                    .background(c.surface2)
                    .then(
                        if (picked) {
                            Modifier.border(2.dp, c.text, CircleShape).padding(2.dp).border(2.dp, c.surface, CircleShape)
                        } else {
                            Modifier
                        },
                    )
                    .press(onClick = { onPick(id) }, label = portraitLabel(id, i)),
                contentAlignment = Alignment.Center,
            ) {
                ProfileAvatar(id, name, Modifier.size(52.dp))
            }
        }
        val initialsOn = avatar == "initials"
        Box(
            Modifier
                .size(60.dp)
                .clip(CircleShape)
                .background(c.surface2)
                .then(
                    if (initialsOn) {
                        Modifier.border(2.dp, c.text, CircleShape).padding(2.dp).border(2.dp, c.surface, CircleShape)
                    } else {
                        Modifier
                    },
                )
                .press(onClick = { onPick("initials") }, label = "Initial"),
            contentAlignment = Alignment.Center,
        ) {
            ProfileAvatar("initials", name, Modifier.size(52.dp))
        }
    }
}

@Composable
fun PinLockToggle(checked: Boolean, onToggle: () -> Unit) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val track = if (checked) c.accent else c.surface3
    val knob = if (checked) c.onAccent else c.text
    val knobX by animateDpAsState(if (checked) 22.dp else 4.dp, tween(if (calm) Motion.CALM_MS else Motion.BASE, easing = Motion.easeOut), label = "pin-toggle")
    Box(
        Modifier
            .size(width = 54.dp, height = 44.dp)
            .press(onClick = onToggle, role = Role.Switch, label = "Lock with a PIN"),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            Modifier
                .size(width = 54.dp, height = 32.dp)
                .clip(Shapes.pill)
                .background(track),
        ) {
            Box(
                Modifier
                    .offset(x = knobX, y = 4.dp)
                    .size(24.dp)
                    .clip(CircleShape)
                    .background(knob),
            )
        }
    }
}

@Composable
fun ThemeTiles(selected: String, onSelect: (String) -> Unit) {
    val scroll = rememberScrollState()
    val surface = LocalTempoColors.current.surface
    Row(
        Modifier
            .fillMaxWidth()
            .horizontalScroll(scroll)
            .padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Spacer(Modifier.width(0.dp))
        THEMES.forEach { t ->
            ThemeTile(t, t.id == selected, surface) { onSelect(t.id) }
        }
        Spacer(Modifier.width(0.dp))
    }
}

@Composable
private fun ThemeTile(theme: TempoTheme, selected: Boolean, ring: Color, onClick: () -> Unit) {
    val t = theme.colors
    val textColor = if (theme.id == "dawn" || theme.id == "chalk") t.text else t.text
    Box(
        Modifier
            .size(width = 96.dp, height = 116.dp)
            .clip(Shapes.md)
            .background(t.bg)
            .then(if (selected) Modifier.border(2.dp, ring, Shapes.md).border(4.dp, textColor, Shapes.md) else Modifier)
            .press(onClick),
        contentAlignment = Alignment.TopStart,
    ) {
        Column(Modifier.padding(12.dp).fillMaxWidth(), verticalArrangement = Arrangement.SpaceBetween) {
            Box(Modifier.size(30.dp).clip(CircleShape).background(t.accent))
            Column {
                Text(theme.name, style = TempoType.bodyStrong.copy(fontSize = 15.sp), color = textColor)
                Text(
                    theme.note,
                    style = TempoType.small,
                    color = textColor.copy(alpha = 0.7f),
                    lineHeight = TempoType.small.fontSize * 1.2f,
                )
            }
        }
    }
}

@Composable
fun PlanPreviewCard(trainGoal: String, kit: List<String>) {
    val c = LocalTempoColors.current
    val plan = remember(trainGoal, kit) { starterPlan(trainGoal, kit) }
    val heroId = plan.items.firstOrNull()?.id ?: "squat"
    val art = EX[heroId]?.img?.replace('-', '_') ?: "squat_woman"
    Box(
        Modifier
            .fillMaxWidth()
            .padding(top = 28.dp)
            .height(260.dp)
            .clip(Shapes.xl)
            .background(c.accent)
            .padding(24.dp),
    ) {
        Column {
            Text("Start\nhere", style = TempoType.title.copy(fontSize = 34.sp, lineHeight = 32.sp), color = c.onAccent)
            Text(
                "${plan.name}.\n${plan.items.size} moves, ${planMinutes(plan.items.size)} minutes.",
                style = TempoType.bodyStrong.copy(fontSize = 14.sp),
                color = c.onAccent.copy(alpha = 0.9f),
                modifier = Modifier.padding(top = 10.dp),
            )
        }
        Art(
            art,
            onAccent = true,
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .fillMaxWidth(0.78f)
                .offset(x = 28.dp, y = 16.dp),
            scale = ContentScale.Fit,
        )
    }
}

@Composable
fun PinDots(filled: Int, shakeKey: Int, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val shake = remember { Animatable(0f) }
    LaunchedEffect(shakeKey) {
        if (shakeKey > 0 && !calm) {
            shake.snapTo(0f)
            shake.animateTo(
                0f,
                animationSpec = keyframes {
                    durationMillis = Motion.SLOW + 100
                    0f at 0
                    -8f at 84
                    8f at 168
                    -6f at 252
                    6f at 336
                    0f at 420
                },
            )
        }
    }
    Row(
        modifier
            .graphicsLayer { translationX = shake.value }
            .semantics { contentDescription = "PIN entry, $filled of 4 digits" },
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        repeat(4) { i ->
            Box(
                Modifier
                    .size(14.dp)
                    .clip(CircleShape)
                    .background(if (i < filled) c.text else c.surface3),
            )
        }
    }
}

@Composable
fun PinPad(onDigit: (String) -> Unit, onDelete: () -> Unit) {
    val c = LocalTempoColors.current
    Column(Modifier.width(280.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        for (row in listOf(listOf("1", "2", "3"), listOf("4", "5", "6"), listOf("7", "8", "9"))) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                row.forEach { d ->
                    PinKey(d, onClick = { onDigit(d) })
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Spacer(Modifier.size(64.dp))
            PinKey("0", onClick = { onDigit("0") })
            Box(
                Modifier
                    .size(64.dp)
                    .clip(CircleShape)
                    .background(c.surface2)
                    .press(onDelete, label = "Delete digit"),
                contentAlignment = Alignment.Center,
            ) {
                TIcon("back", tint = c.muted, size = 22.dp)
            }
        }
    }
}

@Composable
private fun PinKey(digit: String, onClick: () -> Unit) {
    val c = LocalTempoColors.current
    Box(
        Modifier
            .size(64.dp)
            .clip(CircleShape)
            .background(c.surface2)
            .press(onClick, label = digit),
        contentAlignment = Alignment.Center,
    ) {
        Text(digit, style = TempoType.title, color = c.text)
    }
}

@Composable
fun LinkButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, center: Boolean = false) {
    val c = LocalTempoColors.current
    Text(
        text,
        style = TempoType.bodyStrong.copy(
            fontSize = 14.sp,
            fontWeight = FontWeight.Medium,
            textDecoration = TextDecoration.Underline,
        ),
        color = c.text,
        textAlign = if (center) TextAlign.Center else TextAlign.Start,
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 44.dp)
            .press(onClick),
    )
}

fun posterColorsFor(themeId: String): Triple<Color, Color, Boolean> {
    val t = themeById(themeId)
    if (themeId == "chalk") {
        return Triple(t.colors.bg, t.colors.text, false)
    }
    val invertArt = themeId == "dawn"
    return Triple(t.colors.accent, t.colors.onAccent, invertArt)
}