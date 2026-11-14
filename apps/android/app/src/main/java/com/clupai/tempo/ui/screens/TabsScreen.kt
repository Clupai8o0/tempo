package com.clupai.tempo.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.Tab
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoFonts

/** The four tabs plus the floating dock, as the prototype's `renderTab` and `renderTabbar`. */
@Composable
fun TabsScreen() {
    val nav = LocalTempo.current.nav
    val calm = LocalCalm.current
    Column(Modifier.fillMaxSize()) {
        AnimatedContent(
            targetState = nav.tab,
            transitionSpec = { fadeIn(tween(if (calm) Motion.CALM_MS else Motion.BASE)) togetherWith fadeOut(tween(if (calm) Motion.CALM_MS else Motion.FAST)) },
            // Tabs draw their own top bars; keep them clear of the status bar.
            modifier = Modifier.weight(1f).statusBarsPadding(),
            label = "tab",
        ) { tab ->
            when (tab) {
                Tab.Home -> HomeTab()
                Tab.Library -> LibraryTab()
                Tab.Progress -> ProgressTab()
                Tab.You -> YouTab()
            }
        }
        TabBar(nav.tab, onTab = { nav.tab = it }, onTrain = { nav.go(Screen.Preview) })
    }
}

private data class Item(val tab: Tab?, val label: String, val icon: String)

private val ITEMS = listOf(
    Item(Tab.Home, "Home", "home"),
    Item(Tab.Library, "Library", "book"),
    Item(null, "Start workout", "dumbbell"),
    Item(Tab.Progress, "Progress", "chart"),
    Item(Tab.You, "You", "user"),
)

@Composable
private fun TabBar(current: Tab, onTab: (Tab) -> Unit, onTrain: () -> Unit) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val index = ITEMS.indexOfFirst { it.tab == current }
    Box(Modifier.fillMaxWidth().background(c.bg).navigationBarsPadding().padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 12.dp)) {
        BoxWithConstraints(Modifier.fillMaxWidth().height(64.dp).clip(Shapes.pill).background(c.surface).padding(6.dp)) {
            val slot = maxWidth / ITEMS.size
            val x by animateDpAsState(slot * index, tween(if (calm) Motion.CALM_MS else Motion.SLOW, easing = Motion.easeOut), label = "pill")
            Box(Modifier.offset(x = x).width(slot).fillMaxHeight().clip(Shapes.pill).background(c.surface3))
            Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
                for (item in ITEMS) {
                    val tab = item.tab
                    if (tab == null) {
                        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                            Box(
                                Modifier.size(52.dp).press(onClick = onTrain, label = item.label).clip(Shapes.pill).background(c.accent),
                                contentAlignment = Alignment.Center,
                            ) {
                                TIcon(item.icon, tint = c.onAccent, size = 22.dp)
                            }
                        }
                    } else {
                        val on = tab == current
                        val tint by animateColorAsState(if (on) c.text else c.muted, tween(Motion.BASE), label = "tint")
                        Column(
                            Modifier.weight(1f).fillMaxHeight().press(onClick = { onTab(tab) }, role = Role.Tab, label = item.label),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(3.dp, Alignment.CenterVertically),
                        ) {
                            TIcon(item.icon, tint = tint, size = 22.dp)
                            Text(item.label, color = tint, style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Medium, fontSize = 12.sp))
                        }
                    }
                }
            }
        }
    }
}
