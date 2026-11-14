package com.clupai.tempo.ui.screens.workout

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.endBreak
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.heroExercise
import com.clupai.tempo.domain.homeCopy
import com.clupai.tempo.domain.hurtActive
import com.clupai.tempo.domain.hurtFriendlyLine
import com.clupai.tempo.domain.onBreak
import com.clupai.tempo.domain.planFor
import com.clupai.tempo.domain.todayOf
import com.clupai.tempo.domain.todayWeekRest
import com.clupai.tempo.domain.toggleEasyDay
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TCard
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.Tab
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable
fun HomeTabContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = rememberToday()
    val hour = rememberHour()
    WorkoutScale(state.bigText) {
        val catalog = exerciseMap(state.custom)
        val copy = homeCopy(p, today, hour, catalog)
        val dayOne = p.history.isEmpty()
        val restToday = todayWeekRest(p, today)
        val onBreakNow = onBreak(p, today)
        val plan = planFor(p, today, catalog)
        val hero = heroExercise(p, today, catalog)
        val c = LocalTempoColors.current
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Dimens.gutter)
                .padding(top = 20.dp, bottom = Dimens.dockH),
        ) {
            HomeTopBar(
                greetingLine = copy.greeting,
                name = p.name,
                dateSub = formatTopDate(today),
                onYou = { tempo.nav.tab = Tab.You },
                profile = p,
            )
            if (hurtActive(p, today)) {
                TCard(Modifier.fillMaxWidth().padding(bottom = 12.dp), color = c.surface) {
                    Text(hurtFriendlyLine(p), style = TempoType.bodyStrong, color = c.text)
                    LinkText("See changes", onClick = { tempo.nav.go(Screen.Adjusted) })
                }
            }
            val t = todayOf(p, today)
            if (t.easy) {
                RowEasyDay(onUndo = {
                    tempo.store.update { s -> s.copy(profiles = s.profiles.map { if (it.id == p.id) toggleEasyDay(it, today) else it }) }
                })
            }
            if (onBreakNow) {
                BreakCard(until = p.brk?.until.orEmpty(), onEnd = {
                    tempo.store.update { s -> s.copy(profiles = s.profiles.map { if (it.id == p.id) endBreak(it) else it }) }
                })
            } else {
                TodayHeroField(
                    copy = copy,
                    heroImg = hero.img,
                    heroName = hero.name,
                    dayOne = dayOne,
                    restToday = restToday,
                    planNames = plan.map { catalog.getValue(it.id).name },
                    nextHint = copy.nextHint,
                    onStart = { tempo.nav.go(Screen.Preview) },
                    startLabel = copy.startLabel,
                )
            }
            val gapBack = copy.gapBack
            if (gapBack && !dayOne && !restToday && !onBreak(p, today)) {
                LinkText(
                    "Make it an easy day",
                    onClick = {
                        tempo.store.update { s ->
                            s.copy(profiles = s.profiles.map { profile ->
                                if (profile.id == p.id) {
                                    toggleEasyDay(profile, today)
                                } else {
                                    profile
                                }
                            })
                        }
                    },
                    modifier = Modifier.padding(top = 8.dp),
                )
            }
            SectionHead("This week", trailing = if (!dayOne) {
                { LinkText("Plan", onClick = { tempo.nav.go(Screen.Week) }) }
            } else {
                null
            })
            GoalCard(p, today, copy.goal)
            if (dayOne) {
                TCard(Modifier.fillMaxWidth().padding(top = 28.dp)) {
                    Text("Have Claude or ChatGPT? Connect it later in You.", style = TempoType.body, color = c.text2)
                    LinkText("Connect a chat", onClick = { tempo.toasts.show("chat", "Connect later", "Open You when you are ready.") })
                }
            } else {
                WeekTrainingStrip(p, today)
            }
        }
    }
}

@Composable
private fun RowEasyDay(onUndo: () -> Unit) {
    val c = LocalTempoColors.current
    Row(
        Modifier.fillMaxWidth().padding(bottom = 8.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("Easy day. Lighter weights, records stay quiet.", style = TempoType.body, color = c.text2, modifier = Modifier.weight(1f))
        LinkText("Undo", onUndo)
    }
}

@Composable
private fun BreakCard(until: String, onEnd: () -> Unit) {
    val c = LocalTempoColors.current
    if (until.isEmpty()) {
        return
    }
    val locale = Locale.getDefault()
    val formatted = LocalDate.parse(until).format(DateTimeFormatter.ofPattern("d MMMM", locale))
    TCard(Modifier.fillMaxWidth()) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            TIcon("pause", tint = c.muted, size = 18.dp)
            Text("On a break until $formatted", style = TempoType.small, color = c.muted)
        }
        Text("Your week goal is paused.", style = TempoType.section, color = c.text, modifier = Modifier.padding(top = 8.dp))
        Text("Rest is training too. Come back whenever you are ready.", style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 6.dp))
        TButton("End break early", onEnd, Modifier.fillMaxWidth().padding(top = 20.dp), soft = true)
    }
}

@Composable
private fun TodayHeroField(
    copy: com.clupai.tempo.domain.HomeCopy,
    heroImg: String?,
    heroName: String,
    dayOne: Boolean,
    restToday: Boolean,
    planNames: List<String>,
    nextHint: String?,
    onStart: () -> Unit,
    startLabel: String,
) {
    val c = LocalTempoColors.current
    val accent = c.accent
    val onAccent = c.onAccent
    Box(
        Modifier
            .fillMaxWidth()
            .height(368.dp)
            .clip(Shapes.xl)
            .background(accent)
            .padding(24.dp),
    ) {
        val key = artKey(heroImg)
        if (key != null) {
            Art(
                key,
                Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = 28.dp, y = 40.dp)
                    .fillMaxWidth(0.88f)
                    .height(280.dp),
                onAccent = true,
                scale = ContentScale.Fit,
            )
        }
        Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.SpaceBetween, horizontalAlignment = Alignment.Start) {
            Column {
                if (dayOne) {
                    Text("Start here", style = TempoType.bodyStrong, color = onAccent.copy(alpha = 0.85f))
                }
                Text(
                    copy.title,
                    style = TempoType.title,
                    color = onAccent,
                    modifier = Modifier.widthIn(max = 200.dp),
                )
                Text(
                    copy.meta,
                    style = TempoType.body,
                    color = onAccent.copy(alpha = 0.92f),
                    modifier = Modifier.padding(top = 12.dp).widthIn(max = 170.dp),
                )
            }
            Row(
                Modifier
                    .defaultMinSize(minHeight = 52.dp)
                    .clip(Shapes.pill)
                    .background(onAccent)
                    .press(onStart, label = startLabel)
                    .padding(horizontal = 22.dp, vertical = 14.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(startLabel, style = TempoType.bodyStrong, color = accent)
                TIcon("arrow", tint = accent, size = 20.dp)
            }
        }
    }
    if (!dayOne && !restToday && planNames.isNotEmpty()) {
        Text(planNames.joinToString(", "), style = TempoType.small, color = c.muted, modifier = Modifier.padding(top = 14.dp))
    }
    if (nextHint != null) {
        Text(nextHint, style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 8.dp))
    }
}

@Composable
fun rememberToday(): LocalDate {
    // A live date: the app can stay open across midnight, so check again at least once a minute (a timer
    // alone falls behind while the phone sleeps).
    var today by androidx.compose.runtime.remember { androidx.compose.runtime.mutableStateOf(LocalDate.now()) }
    androidx.compose.runtime.LaunchedEffect(Unit) {
        while (true) {
            today = LocalDate.now()
            val now = java.time.LocalDateTime.now()
            val toMidnight = java.time.Duration.between(now, today.plusDays(1).atStartOfDay()).toMillis()
            kotlinx.coroutines.delay(toMidnight.coerceIn(1_000L, 60_000L))
        }
    }
    return today
}

@Composable
fun rememberHour(): Int = androidx.compose.runtime.remember { java.time.LocalTime.now().hour }