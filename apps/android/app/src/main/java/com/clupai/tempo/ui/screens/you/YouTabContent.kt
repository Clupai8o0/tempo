package com.clupai.tempo.ui.screens.you

import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.clupai.tempo.data.Profile
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.startOb
import com.clupai.tempo.ui.screens.onboarding.OnboardSession
import com.clupai.tempo.domain.PRONOUNS
import com.clupai.tempo.domain.exportProfile
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.hurtActive
import com.clupai.tempo.domain.latestMilestones
import com.clupai.tempo.domain.onBreak
import com.clupai.tempo.domain.seedPlansIfNeeded
import com.clupai.tempo.domain.todayOf
import com.clupai.tempo.domain.toggleEasyDay
import com.clupai.tempo.domain.weekLine
import com.clupai.tempo.domain.weekPlanSummary
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

@Composable
internal fun YouTabContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = remember { LocalDate.now() }
    val sheets = tempo.sheets
    val nav = tempo.nav
    val haptic = rememberHaptic()
    YouScrollScreen(Modifier.fillMaxSize(), bigText = state.bigText) {
        YouTopBar(p)
        YouHead(p)
        GoalBlock(p, today, weekLine(p, today))
        IconListRow(
            onClick = { sheets.open { WeekGoalSheet(tempo.store, sheets, today) } },
            icon = "calendar",
            title = "Week goal",
            subtitle = "${p.weekGoal} days a week",
            modifier = Modifier.padding(top = 28.dp),
        )
        IconListRow(
            onClick = {
                tempo.store.patchProfile { seedPlansIfNeeded(it, "pl-${System.currentTimeMillis().toString(36)}") }
                nav.go(Screen.Week, NavKind.Forward)
            },
            icon = "calendar",
            title = "Week plan",
            subtitle = weekPlanSummary(p),
        )
        MilestonesSection(p, onSeeAll = {
            sheets.open {
                MilestonesSheet(p, sheets) { id -> sheets.open { MilestoneSheet(id, p, sheets) } }
            }
        }, onBadge = { id -> sheets.open { MilestoneSheet(id, p, sheets) } })
        IconListRow(onClick = { sheets.open { ReceiptSheet(p, today, sheets, tempo.toasts) } }, icon = "calendar", title = "Last week", subtitle = "Sunday receipt")
        IconListRow(onClick = {
            tempo.store.patchApp { it.copy(current = null) }
            nav.reset(Screen.Who, NavKind.Fade)
        }, icon = "users", title = "Switch person", subtitle = "Who is training")
        IconListRow(onClick = {
            OnboardSession.draft = startOb("add")
            nav.go(Screen.Onboarding(0), NavKind.Forward)
        }, icon = "plus", title = "Add someone", subtitle = "New profile on this phone", modifier = Modifier.padding(top = 4.dp))
        if (p.id == state.owner && state.profiles.any { it.pin != null && it.id != p.id }) {
            IconListRow(onClick = { sheets.open { PinsSheet(tempo.store, sheets, tempo.toasts) } }, icon = "lock", title = "PINs", subtitle = "Remove a PIN someone forgot", modifier = Modifier.padding(top = 4.dp))
        }
        TempoLabel("Training")
        PlainListRow(
            onClick = { tempo.store.patchProfile { toggleEasyDay(it, today) } },
            title = "Easy day",
            subtitle = "Lighter today, records stay quiet",
            onBadge = if (todayOf(p, today).easy) "On" else null,
        )
        PlainListRow(
            onClick = { sheets.open { HurtSheet(tempo.store, sheets, nav, today) } },
            title = "Something hurts",
            subtitle = "Train around it",
            onBadge = p.hurt?.area?.takeIf { hurtActive(p, today) },
        )
        PlainListRow(
            onClick = { sheets.open { BreakSheet(tempo.store, sheets, tempo.toasts, today) } },
            title = "Take a break",
            subtitle = "Pause your week goal for a while",
            onBadge = p.brk?.until?.takeIf { onBreak(p, today) }?.let { "Until ${fmtDate(it)}" },
        )
        YouSettings(p, state.calm, state.haptics, state.restSound, state.bigText, tempo, haptic)
    }
}

@Composable
private fun YouHead(p: Profile) {
    val c = LocalTempoColors.current
    val pron = when (p.pronouns) {
        "name" -> "Use my name"
        else -> p.pronouns
    }
    Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
        ProfileAvatar(p, large = true)
        Text("$pron, training for ${p.goal.lowercase()}", style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 14.sp), color = c.muted)
    }
}

@Composable
private fun MilestonesSection(p: Profile, onSeeAll: () -> Unit, onBadge: (String) -> Unit) {
    val c = LocalTempoColors.current
    val latest = latestMilestones(p, 3)
    Column(Modifier.padding(top = 44.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text("Milestones", style = TempoType.section, color = c.text)
            Text(
                "See all",
                style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.SemiBold, fontSize = 14.sp),
                color = c.accent,
                modifier = Modifier.press(onClick = onSeeAll, label = "See all milestones"),
            )
        }
        if (latest.isEmpty()) {
            Text("Your first milestone is one workout away.", style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 18.dp))
        } else {
            Row(Modifier.fillMaxWidth().padding(top = 18.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                for (m in latest) {
                    Column(
                        Modifier
                            .weight(1f)
                            .press(onClick = { onBadge(m.id) }, label = m.name),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Box(Modifier.size(44.dp).background(c.surface2, Shapes.md), contentAlignment = Alignment.Center) {
                            TIcon(m.icon, size = 22.dp)
                        }
                        Text(m.name, style = TextStyle(fontFamily = TempoFonts.sans, fontWeight = FontWeight.Medium, fontSize = 13.sp, lineHeight = 16.sp), color = c.text)
                    }
                }
            }
        }
    }
}

@Composable
private fun YouSettings(
    p: Profile,
    calm: Boolean,
    haptics: Boolean,
    restSound: Boolean,
    bigText: Boolean,
    tempo: com.clupai.tempo.ui.Tempo,
    haptic: (Boolean) -> Unit,
) {
    val ctx = LocalContext.current
    val c = LocalTempoColors.current
    Column(Modifier.padding(top = 36.dp)) {
        TempoLabel("Theme")
        ThemeTiles(p.theme) { id ->
            haptic(false)
            tempo.store.patchProfile { it.copy(theme = id) }
        }
        TempoLabel("Pronouns")
        OptRow {
            for (key in PRONOUNS.keys) {
                val label = when (key) {
                    "name" -> "Use my name"
                    "any" -> "Any"
                    else -> key
                }
                OptChip(label, p.pronouns == key, onClick = { tempo.store.patchProfile { it.copy(pronouns = key) } })
            }
        }
        TempoLabel("Illustrations")
        OptRow {
            OptChip("People like me", p.figures == "me", onClick = { tempo.store.patchProfile { it.copy(figures = "me") } })
            OptChip("Everyone, rotating", p.figures == "all", onClick = { tempo.store.patchProfile { it.copy(figures = "all") } })
        }
        TempoLabel("Feel")
        SettingToggle("Haptics", "Small buzz on sets and milestones", haptics, onToggle = {
            haptic(false)
            tempo.store.patchApp { it.copy(haptics = !it.haptics) }
        }, label = "Haptics")
        SettingToggle("Calm motion", "Turns off slides and confetti", calm, onToggle = {
            haptic(false)
            tempo.store.patchApp { it.copy(calm = !it.calm) }
        }, label = "Calm motion")
        SettingToggle("Rest timer sound", "A soft chime when rest ends", restSound, onToggle = {
            haptic(false)
            tempo.store.patchApp { it.copy(restSound = !it.restSound) }
        }, label = "Rest timer sound")
        SettingToggle("Larger text", "Bigger type everywhere", bigText, onToggle = {
            haptic(false)
            tempo.store.patchApp { it.copy(bigText = !it.bigText) }
        }, label = "Larger text")
        TempoLabel("Your data")
        IconListRow(
            onClick = {
                val exp = exportProfile(p)
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "application/json"
                    putExtra(Intent.EXTRA_TEXT, exp.json)
                    putExtra(Intent.EXTRA_SUBJECT, exp.filename)
                }
                ctx.startActivity(Intent.createChooser(send, null))
                tempo.toasts.show("download", exp.filename, "")
            },
            icon = "download",
            title = "Export my data",
            subtitle = "A file with your history",
        )
        IconListRow(
            onClick = { tempo.sheets.open { DeleteProfileSheet(tempo.store, tempo.sheets, tempo.nav) } },
            icon = "trash",
            title = "Delete my profile",
            subtitle = "Removes your history from this phone",
            titleColor = c.danger,
        )
        TButton("Reset demo data", onClick = { tempo.sheets.open { ResetAskSheet(tempo.store, tempo.sheets, tempo.nav) } }, soft = true, modifier = Modifier.fillMaxWidth().padding(top = 20.dp))
    }
}