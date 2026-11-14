package com.clupai.tempo.ui.theme

import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.clupai.tempo.R

/** One theme's colours, copied from the prototype's `[data-theme]` blocks. `dark` decides how line art is tinted. */
@Immutable
data class TempoColors(
    val bg: Color,
    val surface: Color,
    val surface2: Color,
    val surface3: Color,
    val text: Color,
    val text2: Color,
    val muted: Color,
    val accent: Color,
    val accent2: Color,
    val onAccent: Color,
    val success: Color,
    val danger: Color,
    val dark: Boolean,
) {
    /** Line art is black ink; on a dark canvas it is drawn in the text colour instead. */
    val ink: Color get() = if (dark) text else Color(0xFF141413)

    /** Art that sits on a solid accent field. */
    val inkOnAccent: Color get() = onAccent
}

@Immutable
data class TempoTheme(val id: String, val name: String, val note: String, val colors: TempoColors)

private val darkOk = Color(0xFF7BD88F)
private val darkBad = Color(0xFFFF6B5E)
private val lightOk = Color(0xFF2F7D46)
private val lightBad = Color(0xFFB3261E)

private fun c(hex: Long) = Color(0xFF000000 or hex)

val THEMES: List<TempoTheme> = listOf(
    TempoTheme("sunset", "Sunset", "Tempo classic", TempoColors(c(0x0c0b0a), c(0x171513), c(0x211e1b), c(0x2e2a26), c(0xf6f2ec), c(0xcfc8bf), c(0x968e84), c(0xff7a17), c(0xffc285), c(0x160b02), darkOk, darkBad, true)),
    TempoTheme("bloom", "Bloom", "Hot coral", TempoColors(c(0x100a0c), c(0x1b1316), c(0x261b1f), c(0x33262b), c(0xf9f1f3), c(0xd6c8cc), c(0x9c8b90), c(0xff6d94), c(0xffc9a8), c(0x1c050c), darkOk, darkBad, true)),
    TempoTheme("tide", "Tide", "Deep water", TempoColors(c(0x080c12), c(0x10161f), c(0x18202c), c(0x232d3c), c(0xf0f4fa), c(0xc4cdd9), c(0x8692a3), c(0x4db8ff), c(0xb3e5ff), c(0x03121f), darkOk, darkBad, true)),
    TempoTheme("grove", "Grove", "Moss and lime", TempoColors(c(0x0a0c09), c(0x131711), c(0x1c2219), c(0x283023), c(0xf3f6ee), c(0xc9d1c1), c(0x8b9683), c(0xb4ee5a), c(0xe6f9bf), c(0x0d1703), darkOk, darkBad, true)),
    TempoTheme("aurora", "Aurora", "Violet night", TempoColors(c(0x0b0a12), c(0x15131e), c(0x1e1b2b), c(0x2a263a), c(0xf4f2fb), c(0xcbc6da), c(0x918ba7), c(0xab94ff), c(0x6ee7d0), c(0x0e0722), darkOk, darkBad, true)),
    TempoTheme("dawn", "Dawn", "Warm paper", TempoColors(c(0xf6f0e8), c(0xece4d9), c(0xe2d8cb), c(0xd3c7b8), c(0x1d1612), c(0x40352e), c(0x64574e), c(0xc43d1a), c(0xe8935a), c(0xfff5ec), lightOk, lightBad, false)),
    TempoTheme("chalk", "Chalk", "Ink on paper", TempoColors(c(0xf2f1ed), c(0xe7e6e1), c(0xdcdbd5), c(0xcccbc4), c(0x141413), c(0x3a3a37), c(0x5f5f5a), c(0x141413), c(0x8a8a84), c(0xf2f1ed), lightOk, lightBad, false)),
)

fun themeById(id: String?): TempoTheme = THEMES.firstOrNull { it.id == id } ?: THEMES.first()

val LocalTempoColors = staticCompositionLocalOf { THEMES.first().colors }

/** True when the person turned on Calm motion in You, or the system asks for reduced motion. */
val LocalCalm = staticCompositionLocalOf { false }

/** Text size multiplier for the "larger text" day mode. */
val LocalTextScale = staticCompositionLocalOf { 1f }

object TempoFonts {
    val display = FontFamily(
        Font(R.font.clash_medium, FontWeight.Medium),
        Font(R.font.clash_semibold, FontWeight.SemiBold),
    )
    val sans = FontFamily(
        Font(R.font.geist_400, FontWeight.Normal),
        Font(R.font.geist_500, FontWeight.Medium),
        Font(R.font.geist_600, FontWeight.SemiBold),
    )
    val mono = FontFamily(Font(R.font.geist_mono_500, FontWeight.Medium))
}

/** Spacing and radii from the prototype's `:root`. */
object Dimens {
    val gutter = 20.dp
    val rSm = 12.dp
    val rMd = 18.dp
    val rLg = 22.dp
    val rXl = 28.dp
    val dockH = 84.dp
    val tap = 44.dp
}

object Shapes {
    val sm = RoundedCornerShape(Dimens.rSm)
    val md = RoundedCornerShape(Dimens.rMd)
    val lg = RoundedCornerShape(Dimens.rLg)
    val xl = RoundedCornerShape(Dimens.rXl)
    val pill = RoundedCornerShape(percent = 50)
}

/** Easing and durations from the prototype's motion rulebook. Under calm motion, use [Motion.CALM_MS]. */
object Motion {
    val easeOut = CubicBezierEasing(0.23f, 1f, 0.32f, 1f)
    val easeInOut = CubicBezierEasing(0.77f, 0f, 0.175f, 1f)
    val easeDrawer = CubicBezierEasing(0.32f, 0.72f, 0f, 1f)
    const val FAST = 140
    const val BASE = 220
    const val SLOW = 320
    const val CALM_MS = 1
}
