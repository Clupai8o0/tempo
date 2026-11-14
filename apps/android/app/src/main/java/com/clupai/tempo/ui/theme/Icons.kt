package com.clupai.tempo.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.unit.dp

/** The prototype's 24px stroke icon set (`ICONS` in index.html), generated from its SVG paths. Tint with `Icon(tint=...)`. */
object TempoIcons {
    private val cache = HashMap<String, ImageVector>()

    private val PATHS: Map<String, List<String>> = mapOf(
        "home" to listOf("M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z"),
        "book" to listOf("M4 4.5A1.5 1.5 0 0 1 5.5 3H20v15H5.5A1.5 1.5 0 0 0 4 19.5z", "M4 19.5A1.5 1.5 0 0 0 5.5 21H20v-3"),
        "dumbbell" to listOf("M6.5 6.5v11M17.5 6.5v11M3.5 9v6M20.5 9v6M6.5 12h11"),
        "chart" to listOf("M4 20V10M10 20V4M16 20v-7M22 20H2"),
        "trophy" to listOf("M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0z", "M17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3"),
        "flame" to listOf("M12 22c4 0 7-2.7 7-6.8 0-3.9-2.9-6.4-4.5-9.2-.6 2.3-1.8 3.6-3 4.2C11.6 7 10.8 4.3 8.7 2 8.4 6.6 5 9.4 5 15.2 5 19.3 8 22 12 22z"),
        "check" to listOf("M5 12.5 10 17.5 19 7"),
        "x" to listOf("M6 6l12 12M18 6 6 18"),
        "search" to listOf("M4 11a7 7 0 1 0 14 0a7 7 0 1 0 -14 0z", "m20 20-3.5-3.5"),
        "plus" to listOf("M12 5v14M5 12h14"),
        "minus" to listOf("M5 12h14"),
        "lock" to listOf("M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1 -2 2h-10a2 2 0 0 1 -2 -2v-6a2 2 0 0 1 2 -2z", "M8 11V7a4 4 0 0 1 8 0v4"),
        "bolt" to listOf("M13 2 4 14h7l-1 8 9-12h-7z"),
        "star" to listOf("m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"),
        "sun" to listOf("M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z", "M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"),
        "compass" to listOf("M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0z", "m15.5 8.5-2 5-5 2 2-5z"),
        "weight" to listOf("M6 8h12l2 12H4z", "M10 5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0z"),
        "calendar" to listOf("M5 5h14a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2z", "M3 10h18M8 3v4M16 3v4"),
        "target" to listOf("M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0z", "M7 12a5 5 0 1 0 10 0a5 5 0 1 0 -10 0z", "M11 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0z"),
        "sparkle" to listOf("M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"),
        "user" to listOf("M8 8a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z", "M4.5 20.5a7.5 7.5 0 0 1 15 0"),
        "users" to listOf("M5.5 8a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0z", "M2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-4-6"),
        "chevron" to listOf("m9 6 6 6-6 6"),
        "back" to listOf("m15 6-6 6 6 6"),
        "swap" to listOf("M7 4 3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7"),
        "pause" to listOf("M9 5v14M15 5v14"),
        "play" to listOf("M7 4.5v15l12-7.5z"),
        "edit" to listOf("M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4"),
        "download" to listOf("M12 4v11M7 10l5 5 5-5M5 20h14"),
        "trash" to listOf("M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"),
        "clock" to listOf("M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z", "M12 7.5V12l3 2"),
        "list" to listOf("M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"),
        "body" to listOf("M10 4.5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0z", "M12 7v7M8 10l4-1 4 1M9.5 21l2.5-7 2.5 7"),
        "wand" to listOf("m4 20 11-11M14 4v3M18.5 5.5l-2 2M20 10h-3M12.5 9.5l2 2"),
        "arrow" to listOf("M5 12h14M13 6l6 6-6 6"),
        "bell" to listOf("M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21a2 2 0 0 0 4 0"),
        "heart" to listOf("M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"),
        "chat" to listOf("M4 5h16v11H9l-5 4z"),
        "link" to listOf("M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1", "M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"),
        "google" to listOf("M20.5 12.2c0-.6-.1-1.2-.2-1.7H12v3.3h4.8a4.1 4.1 0 0 1-1.8 2.7v2.2h2.9c1.7-1.6 2.6-3.9 2.6-6.5z", "M12 21c2.4 0 4.5-.8 5.9-2.2L15 16.6c-.8.5-1.8.9-3 .9a5.2 5.2 0 0 1-4.9-3.6H4.1v2.3A9 9 0 0 0 12 21z", "M7.1 13.9a5.4 5.4 0 0 1 0-3.5V8.1h-3a9 9 0 0 0 0 8.1z", "M12 6.6c1.3 0 2.5.5 3.4 1.3L18 5.4A9 9 0 0 0 4.1 8.1l3 2.3A5.2 5.2 0 0 1 12 6.6z"),
    )

    val names: Set<String> get() = PATHS.keys

    /** Returns the icon called [name]; unknown names fall back to "sparkle" so a typo shows, not crashes. */
    fun get(name: String): ImageVector = cache.getOrPut(name) {
        val paths = PATHS[name] ?: PATHS.getValue("sparkle")
        val b = ImageVector.Builder(name = name, defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f)
        for (d in paths) {
            b.addPath(
                pathData = PathParser().parsePathString(d).toNodes(),
                fill = null,
                stroke = SolidColor(Color.Black),
                strokeLineWidth = 1.75f,
                strokeLineCap = StrokeCap.Round,
                strokeLineJoin = StrokeJoin.Round,
            )
        }
        b.build()
    }
}
