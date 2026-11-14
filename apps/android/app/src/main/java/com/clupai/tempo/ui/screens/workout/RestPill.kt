package com.clupai.tempo.ui.screens.workout

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.dp
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType

class RestController {
    var endMillis by mutableLongStateOf(0L)
        private set
    var totalSec by mutableStateOf(60)
        private set
    /** True from start until the pill has handled expiry (or the rest is skipped). */
    val active: Boolean get() = endMillis != 0L

    fun start(seconds: Int) {
        totalSec = seconds
        endMillis = System.currentTimeMillis() + seconds * 1000L
    }

    fun addSeconds(sec: Int) {
        endMillis += sec * 1000L
        totalSec += sec
    }

    fun stop() {
        endMillis = 0L
    }
}

@Composable
fun rememberRestController(): RestController = remember { RestController() }

@Composable
fun RestPill(
    controller: RestController,
    onDone: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    var leftMs by remember { mutableLongStateOf(0L) }
    val show = controller.endMillis != 0L
    val latestDone by rememberUpdatedState(onDone)
    LaunchedEffect(controller.endMillis) {
        // Expiry is handled inside the loop, so the sound, notice and cleanup always run once.
        while (controller.endMillis != 0L) {
            leftMs = (controller.endMillis - System.currentTimeMillis()).coerceAtLeast(0L)
            if (leftMs == 0L) {
                controller.stop()
                latestDone()
                break
            }
            kotlinx.coroutines.delay(250)
        }
    }
    val progress = if (controller.totalSec > 0) leftMs.toFloat() / (controller.totalSec * 1000f) else 0f
    val offsetY by animateFloatAsState(if (show) 0f else 16f, tween(if (calm) Motion.CALM_MS else 180), label = "rest-y")
    val alpha by animateFloatAsState(if (show) 1f else 0f, tween(if (calm) Motion.CALM_MS else 160), label = "rest-a")
    if (!show && alpha <= 0f) {
        return
    }
    val sec = ((leftMs + 999) / 1000).toInt()
    val label = "${sec / 60}:${(sec % 60).toString().padStart(2, '0')}"
    Row(
        modifier
            .offset(y = offsetY.dp)
            .clip(Shapes.pill)
            .background(c.text)
            .padding(start = 6.dp, end = 8.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        val arcAnim by animateFloatAsState(progress, tween(leftMs.coerceAtMost(1000).toInt().coerceAtLeast(Motion.CALM_MS)), label = "arc")
        Box(Modifier.size(44.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(44.dp)) {
                val stroke = 4.dp.toPx()
                val r = 18.dp.toPx()
                drawCircle(c.bg.copy(alpha = 0.18f), r, style = Stroke(stroke))
                val circumference = 2 * Math.PI.toFloat() * r
                drawArc(
                    color = c.bg,
                    startAngle = -90f,
                    sweepAngle = 360f * arcAnim,
                    useCenter = false,
                    style = Stroke(stroke, cap = StrokeCap.Round),
                    topLeft = center.copy(x = center.x - r, y = center.y - r),
                    size = androidx.compose.ui.geometry.Size(r * 2, r * 2),
                )
            }
        }
        Text(label, style = TempoType.mono, color = c.bg, modifier = Modifier.padding(start = 6.dp))
        Box(
            Modifier.defaultMinSize(minHeight = 44.dp).clip(Shapes.pill).press({ controller.addSeconds(15) }, label = "Add 15 seconds rest"),
            contentAlignment = Alignment.Center,
        ) {
            Text("+15s", style = TempoType.bodyStrong, color = c.bg, modifier = Modifier.padding(horizontal = 12.dp))
        }
        Box(
            Modifier.defaultMinSize(minHeight = 44.dp).clip(Shapes.pill).press({ controller.stop() }, label = "Skip rest"),
            contentAlignment = Alignment.Center,
        ) {
            Text("Skip", style = TempoType.bodyStrong, color = c.bg, modifier = Modifier.padding(horizontal = 12.dp))
        }
    }
}