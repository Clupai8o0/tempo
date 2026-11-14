package com.clupai.tempo.ui.theme

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/** The prototype's type scale. Sizes follow [LocalTextScale] so the larger-text mode reaches every screen. */
object TempoType {
    @Composable
    @ReadOnlyComposable
    private fun s(px: Int): TextUnit = (px * LocalTextScale.current).sp

    /** Screen titles ("Who's training?", "Morning, Maya"). */
    val hero: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = s(44), lineHeight = s(44) * 0.98f, letterSpacing = (-0.02).em)

    /** Card and poster titles. */
    val title: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.SemiBold, fontSize = s(34), lineHeight = s(34) * 1.0f, letterSpacing = (-0.01).em)

    /** Section heads ("This week"). */
    val section: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.display, fontWeight = FontWeight.Medium, fontSize = s(22), lineHeight = s(26))

    val bodyStrong: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.SemiBold, fontSize = s(16), lineHeight = s(22))

    val body: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Normal, fontSize = s(15), lineHeight = s(21))

    val small: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Normal, fontSize = s(13), lineHeight = s(18))

    /** Timers and set numbers. */
    val mono: TextStyle
        @Composable @ReadOnlyComposable get() = TextStyle(fontFamily = TempoFonts.mono, fontWeight = FontWeight.Medium, fontSize = s(22), lineHeight = s(26))
}
