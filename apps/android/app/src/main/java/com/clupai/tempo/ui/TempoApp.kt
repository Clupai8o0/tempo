package com.clupai.tempo.ui

import com.clupai.tempo.domain.hasOwnWorkout
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalActivity
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import com.clupai.tempo.data.TempoStore
import com.clupai.tempo.data.themeId
import com.clupai.tempo.ui.screens.AdjustedScreen
import com.clupai.tempo.ui.screens.DayEditScreen
import com.clupai.tempo.ui.screens.LiftScreen
import com.clupai.tempo.ui.screens.OnboardingScreen
import com.clupai.tempo.ui.screens.PinScreen
import com.clupai.tempo.ui.screens.PreviewScreen
import com.clupai.tempo.ui.screens.SummaryScreen
import com.clupai.tempo.ui.screens.TabsScreen
import com.clupai.tempo.ui.screens.WeekScreen
import com.clupai.tempo.ui.screens.WelcomeScreen
import com.clupai.tempo.ui.screens.WhoScreen
import com.clupai.tempo.ui.screens.WorkoutScreen
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import com.clupai.tempo.ui.theme.themeById
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Sheets: one at a time, like the prototype's `openSheet` / `closeSheet`. */
@Stable
class Sheets {
    var content by mutableStateOf<(@Composable () -> Unit)?>(null)
        private set

    fun open(body: @Composable () -> Unit) {
        content = body
    }

    fun close() {
        content = null
    }

    val isOpen: Boolean get() = content != null
}

/** The top banner, like the prototype's `toast(icon, title, sub)`. A new one replaces the old. */
@Stable
class Toasts {
    data class Toast(val icon: String, val title: String, val sub: String, val id: Long)

    var current by mutableStateOf<Toast?>(null)
        private set

    fun show(icon: String, title: String, sub: String = "") {
        current = Toast(icon, title, sub, System.nanoTime())
    }

    fun dismiss() {
        current = null
    }
}

/** What every screen can reach: state, navigation, sheets and toasts. Read it with `LocalTempo.current`. */
/** Lands on the tabs after picking a person, and reopens their workout if one was left open. */
fun Tempo.enterTabs() {
    nav.tab = Tab.Home
    nav.reset(Screen.Tabs, NavKind.Fade)
    if (hasOwnWorkout(store.state.value)) {
        nav.go(Screen.Workout)
    }
}

class Tempo(val store: TempoStore, val nav: Nav, val sheets: Sheets, val toasts: Toasts)

val LocalTempo = staticCompositionLocalOf<Tempo> { error("No Tempo provided") }

@Composable
fun TempoApp(tempo: Tempo) {
    val state by tempo.store.state.collectAsState()
    val ctx = LocalContext.current
    val systemCalm = remember {
        Settings.Global.getFloat(ctx.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
    val theme = themeById(state.themeId())
    CompositionLocalProvider(
        LocalTempo provides tempo,
        LocalTempoColors provides theme.colors,
        LocalCalm provides (state.calm || systemCalm),
        // A Text with no colour gets the theme's text colour, never Material's default black.
        LocalContentColor provides theme.colors.text,
        LocalTextStyle provides TempoType.body.copy(color = theme.colors.text),
    ) {
        Box(Modifier.fillMaxSize().background(theme.colors.bg)) {
            ScreenHost(tempo.nav)
            ToastHost(tempo.toasts)
            SheetHost(tempo.sheets)
        }
        val activity = LocalActivity.current
        val dark = theme.colors.dark
        SideEffect {
            activity?.window?.let { w ->
                val bars = WindowCompat.getInsetsController(w, w.decorView)
                bars.isAppearanceLightStatusBars = !dark
                bars.isAppearanceLightNavigationBars = !dark
            }
        }
        BackHandler {
            if (!tempo.nav.back()) {
                activity?.finish()
            }
        }
    }
}

@Composable
private fun ScreenHost(nav: Nav) {
    val calm = LocalCalm.current
    AnimatedContent(
        targetState = nav.current,
        transitionSpec = { screenTransition(nav.kind, calm) },
        label = "screen",
    ) { screen ->
        when (screen) {
            Screen.Welcome -> WelcomeScreen()
            is Screen.Onboarding -> OnboardingScreen(screen.step)
            Screen.Who -> WhoScreen()
            is Screen.Pin -> PinScreen(screen.profileId)
            Screen.Tabs -> TabsScreen()
            Screen.Preview -> PreviewScreen()
            Screen.Workout -> WorkoutScreen()
            Screen.Summary -> SummaryScreen()
            is Screen.Lift -> LiftScreen(screen.exerciseId)
            Screen.Week -> WeekScreen()
            is Screen.DayEdit -> DayEditScreen(screen.day)
            Screen.Adjusted -> AdjustedScreen()
        }
    }
}

/** The prototype's view transitions: forward slides in from the right, back from the left, fade elsewhere. */
private fun screenTransition(kind: NavKind, calm: Boolean): ContentTransform {
    if (calm) {
        return fadeIn(tween(Motion.CALM_MS)) togetherWith fadeOut(tween(Motion.CALM_MS))
    }
    val inSpec = tween<androidx.compose.ui.unit.IntOffset>(Motion.SLOW, easing = Motion.easeOut)
    val fade = tween<Float>(Motion.BASE, easing = Motion.easeOut)
    return when (kind) {
        NavKind.Forward -> (slideInHorizontally(inSpec) { it / 4 } + fadeIn(fade)) togetherWith
            (slideOutHorizontally(inSpec) { -it / 8 } + fadeOut(fade))
        NavKind.Back -> (slideInHorizontally(inSpec) { -it / 8 } + fadeIn(fade)) togetherWith
            (slideOutHorizontally(inSpec) { it / 4 } + fadeOut(fade))
        NavKind.Fade -> fadeIn(fade) togetherWith fadeOut(fade)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SheetHost(sheets: Sheets) {
    val body = sheets.content ?: return
    val c = LocalTempoColors.current
    val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    ModalBottomSheet(
        onDismissRequest = { sheets.close() },
        sheetState = state,
        containerColor = c.surface,
        contentColor = c.text,
        shape = Shapes.xl.copy(bottomStart = androidx.compose.foundation.shape.CornerSize(0), bottomEnd = androidx.compose.foundation.shape.CornerSize(0)),
    ) {
        Column(
            Modifier.fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(start = Dimens.gutter, end = Dimens.gutter, bottom = 28.dp),
        ) {
            body()
        }
    }
    LaunchedEffect(sheets.content) {
        if (sheets.content == null) {
            scope.launch { state.hide() }
        }
    }
}

@Composable
private fun ToastHost(toasts: Toasts) {
    val c = LocalTempoColors.current
    val calm = LocalCalm.current
    val toast = toasts.current
    LaunchedEffect(toast?.id) {
        if (toast != null) {
            delay(2600)
            toasts.dismiss()
        }
    }
    Box(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = Dimens.gutter, vertical = 10.dp), contentAlignment = Alignment.TopCenter) {
        AnimatedVisibility(
            visible = toast != null,
            enter = slideInVertically(tween(if (calm) Motion.CALM_MS else Motion.SLOW, easing = Motion.easeOut)) { -it * 2 },
            exit = slideOutVertically(tween(if (calm) Motion.CALM_MS else 200)) { -it * 2 },
        ) {
            val t = toast ?: return@AnimatedVisibility
            // A full-width banner over the top bar reads as deliberate (prototype polish round, 14 Nov).
            Row(
                Modifier.widthIn(max = 420.dp).fillMaxWidth().shadow(16.dp, Shapes.lg).clip(Shapes.lg).background(c.text).padding(10.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.size(36.dp).clip(Shapes.pill).background(c.bg), contentAlignment = Alignment.Center) {
                    TIcon(t.icon, tint = c.accent, size = 18.dp)
                }
                Column {
                    Text(t.title, style = TempoType.bodyStrong, color = c.bg)
                    if (t.sub.isNotEmpty()) {
                        Text(t.sub, style = TempoType.small, color = c.bg.copy(alpha = 0.72f))
                    }
                }
            }
        }
    }
}
