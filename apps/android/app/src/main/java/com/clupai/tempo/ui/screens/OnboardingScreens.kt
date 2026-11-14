package com.clupai.tempo.ui.screens

import kotlin.math.roundToInt
import kotlin.math.max
import com.clupai.tempo.ui.bleed
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.layout.layout
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.PaddingValues
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.clupai.tempo.data.AppState
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.GOAL_ICONS
import com.clupai.tempo.domain.OB_GOALS
import com.clupai.tempo.domain.OB_KIT
import com.clupai.tempo.domain.OnboardDraft
import com.clupai.tempo.domain.demoProfiles
import com.clupai.tempo.domain.finishOnboard
import com.clupai.tempo.domain.nextOnboard
import com.clupai.tempo.domain.obCanContinue
import com.clupai.tempo.domain.obContinueLabel
import com.clupai.tempo.domain.obHistoryBack
import com.clupai.tempo.domain.obPinDigit
import com.clupai.tempo.domain.ownerName
import com.clupai.tempo.domain.pickProfile
import com.clupai.tempo.domain.startOb
import com.clupai.tempo.domain.toggleOnboardKit
import com.clupai.tempo.domain.verifyPin
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.Tab
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TChip
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.screens.onboarding.AvatarPickerRow
import com.clupai.tempo.ui.screens.onboarding.FieldLabel
import com.clupai.tempo.ui.screens.onboarding.LinkButton
import com.clupai.tempo.ui.screens.onboarding.ObOptionChip
import com.clupai.tempo.ui.screens.onboarding.ObStepDots
import com.clupai.tempo.ui.screens.onboarding.OnboardSession
import com.clupai.tempo.ui.screens.onboarding.PinDots
import com.clupai.tempo.ui.screens.onboarding.PinLockToggle
import com.clupai.tempo.ui.screens.onboarding.PinPad
import com.clupai.tempo.ui.screens.onboarding.PlanPreviewCard
import com.clupai.tempo.ui.screens.onboarding.ProfileAvatar
import com.clupai.tempo.ui.screens.onboarding.TempoBrand
import com.clupai.tempo.ui.screens.onboarding.ThemeTiles
import com.clupai.tempo.ui.screens.onboarding.posterColorsFor
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalCalm
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Motion
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import com.clupai.tempo.ui.theme.themeById
import java.time.LocalDate
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
fun WelcomeScreen() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val nav = tempo.nav
    val haptic = rememberHaptic()
    var signingIn by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val c = themeById("sunset").colors
  val narrow = LocalConfiguration.current.screenWidthDp < 360
    val headline = if (narrow) 44.sp else 52.sp

    CompositionLocalProvider(LocalTempoColors provides c) {
        Column(
            Modifier
                .fillMaxSize()
                .background(c.bg)
                .verticalScroll(rememberScrollState()),
        ) {
            Box(
                Modifier
                    .fillMaxWidth()
                    .defaultMinSize(minHeight = 420.dp)
                    .clip(Shapes.xl.copy(topStart = androidx.compose.foundation.shape.CornerSize(0), topEnd = androidx.compose.foundation.shape.CornerSize(0)))
                    .background(c.accent)
                    .statusBarsPadding()
                    .padding(top = 12.dp, bottom = 32.dp)
                    .padding(horizontal = Dimens.gutter),
            ) {
                Art(
                    "squat_woman",
                    onAccent = true,
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .width(if (narrow) 300.dp else 390.dp)
                        .height(if (narrow) 400.dp else 520.dp)
                        .offset(x = if (narrow) 150.dp else 120.dp, y = if (narrow) 0.dp else 20.dp),
                    scale = ContentScale.Fit,
                )
                Column(Modifier.fillMaxWidth()) {
                    TempoBrand(onAccent = true)
                    Spacer(Modifier.weight(1f))
                    Text(
                        "Train like yourself.",
                        style = TempoType.hero.copy(fontSize = headline, lineHeight = headline * 0.92f),
                        color = c.onAccent,
                        modifier = Modifier.fillMaxWidth(0.9f),
                    )
                    Text(
                        "An illustrated gym log for everyone in the house.",
                        style = TempoType.bodyStrong.copy(fontSize = 16.sp, lineHeight = 21.6.sp),
                        color = c.onAccent.copy(alpha = 0.92f),
                        modifier = Modifier.padding(top = 14.dp).fillMaxWidth(0.85f),
                    )
                    Row(
                        Modifier
                            .padding(top = 28.dp)
                            .fillMaxWidth()
                            .defaultMinSize(minHeight = 52.dp)
                            .clip(Shapes.pill)
                            .background(c.onAccent)
                            .then(
                                if (signingIn) {
                                    Modifier
                                } else {
                                    Modifier.press(onClick = {
                                        if (state.profiles.isEmpty()) {
                                            haptic(false)
                                            signingIn = true
                                            scope.launch {
                                                delay(600)
                                                signingIn = false
                                                if (nav.current == Screen.Welcome && tempo.store.state.value.profiles.isEmpty()) {
                                                    OnboardSession.draft = startOb("first")
                                                    nav.go(Screen.Onboarding(0), NavKind.Forward)
                                                }
                                            }
                                        }
                                    })
                                },
                            )
                            .padding(horizontal = 26.dp),
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        TIcon("google", tint = c.accent, size = 20.dp)
                        Text(
                            "Continue with Google",
                            style = TempoType.bodyStrong,
                            color = c.accent,
                            modifier = Modifier.padding(start = 10.dp),
                        )
                    }
                }
            }
            Text(
                "Your training stays private unless you share it.",
                style = TempoType.small,
                color = c.muted,
                modifier = Modifier.padding(horizontal = Dimens.gutter).padding(top = 18.dp),
            )
            LinkButton(
                "Explore a demo household",
                onClick = {
                    haptic(false)
                    val today = LocalDate.now()
                    tempo.store.update {
                        it.copy(
                            profiles = demoProfiles(today),
                            owner = "maya",
                            current = null,
                        )
                    }
                    nav.go(Screen.Who, NavKind.Forward)
                },
                modifier = Modifier.padding(horizontal = Dimens.gutter).padding(top = 22.dp),
                center = true,
            )
        }
    }
}

@Composable
fun OnboardingScreen(step: Int) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val nav = tempo.nav
    val haptic = rememberHaptic()
    if (OnboardSession.draft == null) {
        OnboardSession.draft = startOb()
    }
    val d = OnboardSession.draft ?: return
    val theme = themeById(d.theme)

    BackHandler {
        handleObBack(state, d, tempo)
    }

    val calm = LocalCalm.current
    CompositionLocalProvider(LocalTempoColors provides theme.colors) {
        Box(Modifier.fillMaxSize().background(theme.colors.bg)) {
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = Dimens.gutter)
                    .padding(top = 8.dp, bottom = 148.dp),
            ) {
                Row(Modifier.fillMaxWidth().height(48.dp), verticalAlignment = Alignment.CenterVertically) {
                    TIconButton(icon = "back", label = "Back", onClick = {
                        handleObBack(state, d, tempo)
                    })
                    Spacer(Modifier.weight(1f))
                }
                AnimatedContent(
                    targetState = d.step to OnboardSession.backAnim,
                    transitionSpec = {
                        val back = targetState.second
                        val ms = if (calm) Motion.CALM_MS else 280
                        val slideSpec = tween<IntOffset>(ms, easing = Motion.easeOut)
                        val fadeSpec = tween<Float>(ms, easing = Motion.easeOut)
                        if (back) {
                            (slideInHorizontally(slideSpec) { -it / 6 } + fadeIn(fadeSpec)) togetherWith
                                (slideOutHorizontally(slideSpec) { it / 6 } + fadeOut(fadeSpec))
                        } else {
                            (slideInHorizontally(slideSpec) { it / 6 } + fadeIn(fadeSpec)) togetherWith
                                (slideOutHorizontally(slideSpec) { -it / 6 } + fadeOut(fadeSpec))
                        }
                    },
                    label = "ob-step",
                ) { (s, _) ->
                    when (s) {
                        0 -> ObStepName(d) { patch -> OnboardSession.draft = patch }
                        1 -> ObStepGoals(d) { patch -> OnboardSession.draft = patch }
                        2 -> ObStepTheme(d) { patch -> OnboardSession.draft = patch }
                        else -> ObStepPin(d, state, tempo, haptic) { patch -> OnboardSession.draft = patch }
                    }
                }
            }
            if (d.step < 3) {
                val can = obCanContinue(d, d.step)
                Box(
                    Modifier
                        .align(Alignment.BottomCenter)
                        .fillMaxWidth()
                        .background(theme.colors.bg)
                        .padding(horizontal = Dimens.gutter)
                        .padding(top = 12.dp, bottom = 28.dp),
                ) {
                    TButton(
                        text = obContinueLabel(d.step),
                        onClick = {
                            val now = System.currentTimeMillis()
                            val result = nextOnboard(state, d, now)
                            if (result.draft == null) {
                                finishOnboarding(tempo, result.state, d)
                            } else {
                                haptic(d.step == 2)
                                OnboardSession.backAnim = false
                                OnboardSession.draft = result.draft
                                nav.go(Screen.Onboarding(result.draft!!.step), NavKind.Forward)
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                        enabled = can,
                        icon = "arrow",
                    )
                }
            }
        }
    }
}

private fun handleObBack(state: AppState, draft: OnboardDraft, tempo: com.clupai.tempo.ui.Tempo) {
    val nav = tempo.nav
    if (draft.step == 0) {
        OnboardSession.clearDraft()
        val dest = when {
            state.me() != null -> Screen.Tabs
            state.profiles.isNotEmpty() -> Screen.Who
            else -> Screen.Welcome
        }
        nav.reset(dest, NavKind.Back)
        return
    }
    val back = obHistoryBack(draft)
    if (back == null) {
        OnboardSession.clearDraft()
        val dest = when {
            state.me() != null -> Screen.Tabs
            state.profiles.isNotEmpty() -> Screen.Who
            else -> Screen.Welcome
        }
        nav.reset(dest, NavKind.Back)
    } else {
        OnboardSession.backAnim = true
        OnboardSession.draft = back
        if (back.step < draft.step) {
            nav.back()
        }
    }
}

private fun finishOnboarding(tempo: com.clupai.tempo.ui.Tempo, state: AppState, draft: OnboardDraft) {
    val nav = tempo.nav
    val wasFirst = draft.mode == "first"
    val name = draft.name.trim().ifEmpty { "Guest" }
    tempo.store.update { state }
    OnboardSession.clearDraft()
    if (wasFirst) {
        nav.tab = Tab.Home
        nav.reset(Screen.Tabs, NavKind.Fade)
        tempo.toasts.show("check", "Welcome, $name", "")
    } else {
        val dest = if (state.me() != null) Screen.Tabs else Screen.Who
        nav.reset(dest, NavKind.Back)
        val sub = if (state.profiles.lastOrNull()?.pin != null) "Locked with a PIN" else ""
        tempo.toasts.show("check", "$name added", sub)
    }
}

@Composable
private fun ObStepName(draft: OnboardDraft, onDraft: (OnboardDraft) -> Unit) {
    val haptic = rememberHaptic()
    val title = if (draft.mode == "add") "Add someone" else "What should we call you?"
    val nameLabel = if (draft.mode == "add") "Their name" else "Your name"
    val picLabel = if (draft.mode == "add") "Their picture" else "Your picture"
    val pronouns = listOf("She/her" to "she/her", "He/him" to "he/him", "They/them" to "they/them", "Just my name" to "name")
    Column {
        if (draft.step < 3) {
            ObStepDots(draft.step)
        }
        Text(title, style = TempoType.title.copy(fontSize = 28.sp), modifier = Modifier.padding(bottom = 4.dp))
        FieldLabel("Name")
        val c = LocalTempoColors.current
        BasicTextField(
            value = draft.name,
            onValueChange = { onDraft(draft.copy(name = it.take(20))) },
            modifier = Modifier
                .fillMaxWidth()
                .height(58.dp)
                .clip(Shapes.md)
                .background(c.surface2)
                .padding(horizontal = 18.dp),
            textStyle = TempoType.bodyStrong.copy(fontSize = 18.sp, color = c.text),
            singleLine = true,
            cursorBrush = SolidColor(c.accent),
            decorationBox = { inner ->
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.CenterStart) {
                    if (draft.name.isEmpty()) {
                        Text(
                            if (draft.mode == "add") "Their name" else "First name",
                            style = TempoType.bodyStrong.copy(fontSize = 18.sp),
                            color = c.muted,
                        )
                    }
                    inner()
                }
            },
        )
        FieldLabel("Pronouns")
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            pronouns.forEach { (lbl, v) ->
                ObOptionChip(text = lbl, selected = draft.pronouns == v, onClick = {
                    haptic(false)
                    onDraft(draft.copy(pronouns = v))
                })
            }
        }
        FieldLabel(picLabel)
        AvatarPickerRow(draft.avatar, draft.name) { id ->
            haptic(false)
            onDraft(draft.copy(avatar = id))
        }
        FieldLabel("Figures in the app")
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            ObOptionChip(text = "Like me", selected = draft.figures == "me", onClick = { onDraft(draft.copy(figures = "me")) })
            ObOptionChip(text = "Everyone mixed", selected = draft.figures == "all", onClick = { onDraft(draft.copy(figures = "all")) })
        }
        if (draft.mode == "add") {
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(top = 28.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text("Lock with a PIN", style = TempoType.bodyStrong)
                PinLockToggle(draft.pinLock) {
                    haptic(false)
                    onDraft(draft.copy(pinLock = !draft.pinLock))
                }
            }
            Text(
                "${draft.name.trim().ifEmpty { "They" }} can claim this profile with their own Google sign-in later.",
                style = TempoType.body,
                color = c.muted,
                modifier = Modifier.padding(top = 18.dp),
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ObStepGoals(draft: OnboardDraft, onDraft: (OnboardDraft) -> Unit) {
    val haptic = rememberHaptic()
    val c = LocalTempoColors.current
    Column {
        ObStepDots(1)
        Text("What are you training for?", style = TempoType.title.copy(fontSize = 28.sp))
        OB_GOALS.forEach { goal ->
            val on = draft.trainGoal == goal
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(vertical = 4.dp)
                    .clip(Shapes.md)
                    .background(if (on) c.surface2 else Color.Transparent)
                    .press(onClick = {
                        haptic(false)
                        onDraft(draft.copy(trainGoal = goal))
                    }),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    Modifier
                        .padding(6.dp)
                        .size(52.dp)
                        .clip(Shapes.sm)
                        .background(if (on) c.accent else c.surface2),
                    contentAlignment = Alignment.Center,
                ) {
                    TIcon(GOAL_ICONS[goal] ?: "target", tint = if (on) c.onAccent else c.text, size = 24.dp)
                }
                Text(goal, style = TempoType.bodyStrong, modifier = Modifier.padding(start = 4.dp))
            }
        }
        FieldLabel("Where do you train?")
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            OB_KIT.forEach { k ->
                TChip(k, draft.kit.contains(k), {
                    haptic(false)
                    onDraft(toggleOnboardKit(draft, k))
                })
            }
        }
        FieldLabel("Days a week")
        val days = (1..7).toList()
        val narrow = LocalConfiguration.current.screenWidthDp < 360
        val columns = if (narrow) 4 else 7
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            days.chunked(columns).forEach { row ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    row.forEach { day ->
                        ObOptionChip(
                            day.toString(),
                            draft.weekGoal == day,
                            onClick = { onDraft(draft.copy(weekGoal = day)) },
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ObStepTheme(draft: OnboardDraft, onDraft: (OnboardDraft) -> Unit) {
    val haptic = rememberHaptic()
    Column {
        ObStepDots(2)
        Text("Make it yours.", style = TempoType.title.copy(fontSize = 28.sp))
        ThemeTiles(draft.theme) { id ->
            haptic(false)
            onDraft(draft.copy(theme = id))
        }
        PlanPreviewCard(draft.trainGoal, draft.kit)
    }
}

@Composable
private fun ObStepPin(
    draft: OnboardDraft,
    state: AppState,
    tempo: com.clupai.tempo.ui.Tempo,
    haptic: (Boolean) -> Unit,
    onDraft: (OnboardDraft) -> Unit,
) {
    var shakeKey by remember { mutableIntStateOf(0) }
    val title = if (draft.pinPhase == "confirm") "Type it again" else "Choose a PIN"
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(title, style = TempoType.title.copy(fontSize = 28.sp), textAlign = TextAlign.Center, modifier = Modifier.padding(top = 24.dp))
        PinDots(draft.pinBuf.length, shakeKey, Modifier.padding(vertical = 32.dp))
        PinPad(
            onDigit = { d ->
                haptic(false)
                val now = System.currentTimeMillis()
                val result = obPinDigit(state, draft, d, now)
                if (result.wrongPin) {
                    shakeKey++
                    haptic(true)
                }
                if (result.draft == null && !result.wrongPin) {
                    finishOnboarding(tempo, result.state, draft)
                } else if (result.draft != null) {
                    onDraft(result.draft)
                }
            },
            onDelete = {
                if (draft.pinBuf.isNotEmpty()) {
                    onDraft(draft.copy(pinBuf = draft.pinBuf.dropLast(1)))
                }
            },
        )
    }
}

@Composable
fun WhoScreen() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val nav = tempo.nav
    val haptic = rememberHaptic()
    val screenW = LocalConfiguration.current.screenWidthDp.dp
    val posterW = screenW * 0.78f
    val addW = screenW * 0.58f

    Column(
        Modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .padding(horizontal = Dimens.gutter)
            .padding(top = 20.dp, bottom = 28.dp),
    ) {
        Text(
            "Who's\ntraining?",
            style = TempoType.hero.copy(fontSize = 60.sp, lineHeight = 54.sp),
            modifier = Modifier.padding(top = 32.dp, bottom = 26.dp),
        )
        // `.stage`: fills the rest of the screen (at least 360dp) and runs edge to edge past the gutter.
        LazyRow(
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            contentPadding = PaddingValues(horizontal = Dimens.gutter),
            modifier = Modifier.bleed(Dimens.gutter).weight(1f).heightIn(min = 360.dp),
        ) {
            itemsIndexed(state.profiles) { i, profile ->
                val (bg, fg, invert) = posterColorsFor(profile.theme)
                PosterCard(
                    name = profile.name,
                    avatar = profile.avatar,
                    bg = bg,
                    fg = fg,
                    invertArt = invert,
                    modifier = Modifier.width(posterW).fillMaxHeight(),
                    onClick = {
                            haptic(i == 0)
                            val picked = pickProfile(state, profile.id)
                            when (picked.screen) {
                                "pin" -> {
                                    OnboardSession.clearPin()
                                    nav.go(Screen.Pin(profile.id), NavKind.Forward)
                                }
                                "tabs" -> {
                                    tempo.store.update { picked.state }
                                    nav.tab = Tab.Home
                                    nav.reset(Screen.Tabs, NavKind.Fade)
                                }
                            }
                    },
                )
            }
            item {
                val c = LocalTempoColors.current
                Box(
                    Modifier
                        .width(addW)
                        .fillMaxHeight()
                        .clip(Shapes.xl)
                        .background(c.surface)
                        .press({
                            haptic(false)
                            OnboardSession.draft = startOb(if (state.profiles.isNotEmpty()) "add" else "first")
                            nav.go(Screen.Onboarding(0), NavKind.Forward)
                        }),
                ) {
                    Column(Modifier.padding(22.dp).fillMaxSize()) {
                        TIcon("plus", tint = c.muted, size = 56.dp)
                        Spacer(Modifier.weight(1f))
                        Text(
                            "Add\nsomeone",
                            style = TempoType.title.copy(fontSize = 34.sp, lineHeight = 32.sp),
                            color = c.text,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun PosterCard(
    name: String,
    avatar: String,
    bg: androidx.compose.ui.graphics.Color,
    fg: androidx.compose.ui.graphics.Color,
    invertArt: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Box(
        modifier
            .clip(Shapes.xl)
            .background(bg)
            .press(onClick),
    ) {
        if (avatar != "initials") {
            // `.poster-art`: a square sized from the card, max(78% of its height, 132% of its width), its left edge
            // at 50% less 44% of its own size, its bottom 12% below the card. The card clips the overflow.
            Art(
                avatar.replace('-', '_'),
                modifier = Modifier.layout { m, cons ->
                    val w = cons.maxWidth
                    val h = cons.maxHeight
                    val size = max(h * 0.78f, w * 1.32f).roundToInt()
                    val placeable = m.measure(Constraints.fixed(size, size))
                    layout(w, h) {
                        placeable.place((w / 2f - 0.44f * size).roundToInt(), (h * 1.12f - size).roundToInt())
                    }
                },
                onAccent = !invertArt,
            )
        }
        Text(
            name,
            style = TempoType.title.copy(fontSize = 50.sp, lineHeight = 47.sp),
            color = fg,
            modifier = Modifier.padding(22.dp),
        )
        if (avatar == "initials") {
            Text(
                name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "?",
                style = TempoType.hero.copy(fontSize = 200.sp),
                color = fg.copy(alpha = 0.22f),
                modifier = Modifier.align(Alignment.BottomEnd).padding(end = 12.dp, bottom = 8.dp),
            )
        }
    }
}

@Composable
fun PinScreen(profileId: String) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val profile = state.profiles.find { it.id == profileId } ?: return
    val nav = tempo.nav
    val haptic = rememberHaptic()
    var pinBuf by remember { mutableStateOf(OnboardSession.pinBuf) }
    var shakeKey by remember { mutableIntStateOf(0) }
    val c = LocalTempoColors.current

    Column(
        Modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .padding(horizontal = Dimens.gutter)
            .padding(top = 12.dp, bottom = 28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            TIconButton(icon = "back", label = "Back to people", onClick = {
                OnboardSession.clearPin()
                if (!nav.back()) {
                    nav.reset(Screen.Who, NavKind.Back)
                }
            })
        }
        ProfileAvatar(profile.avatar, profile.name, Modifier.padding(top = 8.dp, bottom = 18.dp), large = true)
        Text(profile.name, style = TempoType.title.copy(fontSize = 32.sp))
        PinDots(pinBuf.length, shakeKey, Modifier.padding(vertical = 28.dp))
        PinPad(
            onDigit = { d ->
                haptic(false)
                pinBuf += d
                OnboardSession.pinBuf = pinBuf
                if (pinBuf.length >= 4) {
                    val result = verifyPin(state, profileId, pinBuf)
                    if (result.accepted) {
                        tempo.store.update { result.state }
                        OnboardSession.clearPin()
                        nav.tab = Tab.Home
                        nav.reset(Screen.Tabs, NavKind.Fade)
                    } else {
                        pinBuf = ""
                        OnboardSession.pinBuf = ""
                        shakeKey++
                        haptic(true)
                    }
                }
            },
            onDelete = {
                if (pinBuf.isNotEmpty()) {
                    pinBuf = pinBuf.dropLast(1)
                    OnboardSession.pinBuf = pinBuf
                }
            },
        )
        LinkButton(
            "Forgot PIN? Ask ${ownerName(state)}",
            onClick = { tempo.toasts.show("lock", "Ask for help", "${ownerName(state)} can remove it in You, under PINs.") },
            modifier = Modifier.padding(top = 28.dp),
            center = true,
        )
    }
}