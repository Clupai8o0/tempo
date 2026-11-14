package com.clupai.tempo.ui

import androidx.compose.ui.unit.sp
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoIcons
import com.clupai.tempo.ui.theme.TempoType

/*
 * Shared parts every screen uses, matching the prototype's CSS classes. Build screens from these, and from
 * TempoType / LocalTempoColors / Dimens / Shapes / Motion, never from raw colours or Material defaults.
 */

/** The prototype's `.press`: a quick scale-down while pressed. Off under calm motion. */
@Composable
fun Modifier.press(
    onClick: () -> Unit,
    enabled: Boolean = true,
    role: Role = Role.Button,
    label: String? = null,
): Modifier {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val calm = LocalCalm.current
    val scale by animateFloatAsState(
        targetValue = if (pressed && !calm) 0.97f else 1f,
        animationSpec = tween(if (calm) Motion.CALM_MS else Motion.FAST, easing = Motion.easeOut),
        label = "press",
    )
    val semantic = if (label != null) Modifier.semantics { contentDescription = label } else Modifier
    return this
        .graphicsLayer { scaleX = scale; scaleY = scale }
        .then(semantic)
        .clickable(interactionSource = source, indication = null, enabled = enabled, role = role, onClick = onClick)
}

/**
 * Lets a row run edge to edge inside a padded column (the prototype's negative-margin chip rows).
 * Compose padding can't be negative, so this widens the measured width and recentres it.
 */
fun Modifier.bleed(horizontal: Dp): Modifier = layout { measurable, constraints ->
    val extra = (horizontal * 2).roundToPx()
    val wide = constraints.copy(
        minWidth = (constraints.minWidth + extra).coerceAtLeast(0),
        maxWidth = if (constraints.hasBoundedWidth) constraints.maxWidth + extra else constraints.maxWidth,
    )
    val placeable = measurable.measure(wide)
    val width = (placeable.width - extra).coerceAtLeast(0)
    layout(width, placeable.height) {
        placeable.place(-extra / 2, 0)
    }
}

/** A light tick on set done, PRs and toggles, like the prototype's `haptic()`. */
@Composable
fun rememberHaptic(): (strong: Boolean) -> Unit {
    val h = LocalHapticFeedback.current
    return remember(h) { { strong -> h.performHapticFeedback(if (strong) HapticFeedbackType.LongPress else HapticFeedbackType.TextHandleMove) } }
}

@Composable
fun TIcon(name: String, modifier: Modifier = Modifier, tint: Color = LocalTempoColors.current.text, size: Dp = 24.dp) {
    Icon(TempoIcons.get(name), contentDescription = null, modifier = modifier.size(size), tint = tint)
}

/**
 * Line art from `res/drawable/art_*.webp` (the prototype's `img/`), e.g. `Art("squat_woman")`.
 * Black ink on transparent, tinted to the theme's ink colour, or [onAccent] when it sits on an accent field.
 */
@Composable
fun Art(name: String, modifier: Modifier = Modifier, onAccent: Boolean = false, scale: ContentScale = ContentScale.Fit) {
    val c = LocalTempoColors.current
    val ctx = LocalContext.current
    val id = remember(name) { ctx.resources.getIdentifier("art_$name", "drawable", ctx.packageName) }
    if (id == 0) {
        return
    }
    Image(
        painter = painterResource(id),
        contentDescription = null,
        modifier = modifier,
        contentScale = scale,
        colorFilter = ColorFilter.tint(if (onAccent) c.inkOnAccent else c.ink),
    )
}

/** `.btn`: the accent pill. `.btn.soft` when [soft]. `.btn.block` with Modifier.fillMaxWidth(). */
@Composable
fun TButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    soft: Boolean = false,
    enabled: Boolean = true,
    icon: String? = null,
) {
    val c = LocalTempoColors.current
    val bg = if (soft) c.surface2 else c.accent
    val fg = if (soft) c.text else c.onAccent
    Row(
        modifier = modifier
            .defaultMinSize(minHeight = 52.dp)
            .clip(Shapes.pill)
            .background(if (enabled) bg else c.surface2)
            .press(onClick, enabled)
            .padding(horizontal = 22.dp, vertical = 14.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(text, style = TempoType.bodyStrong, color = if (enabled) fg else c.muted)
        if (icon != null) {
            TIcon(icon, tint = if (enabled) fg else c.muted, size = 20.dp)
        }
    }
}

/** `.icon-btn`: a 44dp round button on the surface colour. */
@Composable
fun TIconButton(icon: String, label: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Box(
        modifier = modifier
            .size(Dimens.tap)
            .clip(Shapes.pill)
            .background(c.surface)
            .press(onClick, label = label),
        contentAlignment = Alignment.Center,
    ) {
        TIcon(icon, size = 20.dp)
    }
}

/** `.chip`: a pill that is filled when [selected] (time choices, filters, goal picks). */
@Composable
fun TChip(text: String, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val c = LocalTempoColors.current
    Box(
        modifier = modifier
            .defaultMinSize(minHeight = Dimens.tap)
            .clip(Shapes.pill)
            .background(if (selected) c.text else c.surface2)
            .press(onClick, role = Role.RadioButton)
            .padding(horizontal = 18.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, style = TempoType.bodyStrong, color = if (selected) c.bg else c.text)
    }
}

/** `.card`: a rounded surface block. */
@Composable
fun TCard(modifier: Modifier = Modifier, color: Color = LocalTempoColors.current.surface, content: @Composable () -> Unit) {
    Box(modifier = modifier.clip(Shapes.xl).background(color).padding(20.dp)) {
        content()
    }
}

private val LOGO: ImageVector = ImageVector.Builder(
    name = "logo",
    defaultWidth = 32.dp,
    defaultHeight = 32.dp,
    viewportWidth = 32f,
    viewportHeight = 32f,
).addPath(
    pathData = PathParser().parsePathString("M5 16h4l3-8 4 16 4-12 2 4h5").toNodes(),
    fill = null,
    stroke = SolidColor(Color.Black),
    strokeLineWidth = 2.6f,
    strokeLineCap = StrokeCap.Round,
    strokeLineJoin = StrokeJoin.Round,
).build()

/** The prototype's `LOGO` mark, as `.brand svg`: 26dp in the accent colour. */
@Composable
fun TempoLogo(modifier: Modifier = Modifier, size: Dp = 26.dp) {
    Icon(LOGO, contentDescription = "Tempo", tint = LocalTempoColors.current.accent, modifier = modifier.size(size))
}

/**
 * `.avatar`: a circle on surface-2. A portrait is cropped as `object-fit: cover; scale(1.12) translateY(5%)`;
 * "initials" shows the first letter in the accent (`.initials`, 19px, or 28px at the 64dp `.lg` size).
 */
@Composable
fun TAvatar(avatar: String, name: String, modifier: Modifier = Modifier, size: Dp = 44.dp) {
    val c = LocalTempoColors.current
    Box(modifier.size(size).clip(CircleShape).background(c.surface2), contentAlignment = Alignment.Center) {
        if (avatar == "initials") {
            Text(
                name.trim().take(1).uppercase(),
                style = TempoType.section.copy(fontSize = if (size >= 64.dp) 28.sp else 19.sp, lineHeight = if (size >= 64.dp) 28.sp else 19.sp),
                color = c.accent,
            )
        } else {
            Art(
                avatar.replace('-', '_'),
                modifier = Modifier.size(size).graphicsLayer {
                    scaleX = 1.12f
                    scaleY = 1.12f
                    translationY = this.size.height * 0.05f
                },
                scale = ContentScale.Crop,
            )
        }
    }
}
