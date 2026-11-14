package com.clupai.tempo.ui.screens.you

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.ISO_DAYS
import com.clupai.tempo.domain.ISO_LETTER
import com.clupai.tempo.domain.dateForIsoWeekday
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.hurtChanges
import com.clupai.tempo.domain.hurtFriendlyLine
import com.clupai.tempo.domain.planItemTags
import com.clupai.tempo.domain.savePlan
import com.clupai.tempo.domain.seedPlansIfNeeded
import com.clupai.tempo.domain.sessionPlan
import com.clupai.tempo.domain.weekRangeSub
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

@Composable
internal fun WeekPlanScreen() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = remember { LocalDate.now() }
    LaunchedEffect(Unit) {
        tempo.store.patchProfile { seedPlansIfNeeded(it, "pl-${System.currentTimeMillis().toString(36)}") }
    }
    val historyDates = remember(p.history) { p.history.map { it.date }.toSet() }
    YouScrollScreen(Modifier.fillMaxSize(), bigText = state.bigText) {
        PlanScreenTop("This week", weekRangeSub(today), onBack = { tempo.nav.back() })
        Column(verticalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(top = 8.dp)) {
            for (i in 0 until 7) {
                val n = i + 1
                val key = dateForIsoWeekday(n, today)
                val wd = ISO_LETTER[i]
                val num = LocalDate.parse(key).dayOfMonth
                val pid = p.week[n.toString()]
                val plan = pid?.let { id -> p.plans.find { it.id == id } }
                val name = plan?.name ?: "Rest"
                val off = plan == null
                val todayDay = key == today.toString()
                val done = key in historyDates
                PlanDayRow(i, num, name, off, todayDay, done) {
                    tempo.sheets.open { PlanDaySheet(n, tempo.store, tempo.sheets, tempo.nav) }
                }
            }
        }
        Text(
            "Same plan every week until you change it.",
            style = TempoType.small,
            color = LocalTempoColors.current.muted,
            modifier = Modifier.padding(top = 22.dp),
        )
    }
}

@Composable
private fun PlanDayRow(dayIndex: Int, num: Int, name: String, off: Boolean, today: Boolean, done: Boolean, onClick: () -> Unit) {
    val c = LocalTempoColors.current
    val tint = if (today) c.accent else c.text
    Row(
        Modifier
            .fillMaxWidth()
            .press(onClick = onClick, label = "${ISO_DAYS[dayIndex]}, $name"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Column(Modifier.width(52.dp)) {
            Text(ISO_LETTER[dayIndex], style = TempoType.mono, color = tint)
            Text(num.toString(), style = TempoType.small, color = if (today) c.accent else c.muted)
        }
        Text(name, style = TempoType.bodyStrong, color = if (off) c.muted else tint, modifier = Modifier.weight(1f))
        if (done) {
            TIcon("check", tint = c.accent, size = 20.dp)
        }
    }
}

@Composable
internal fun DayEditPlanScreen(day: Int) {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = remember { LocalDate.now() }
    val catalog = remember(state.custom) { exerciseMap(state.custom) }
    val edit = PlanEditHolder.current ?: remember(day) {
        EditPlanState(day, com.clupai.tempo.data.Plan(name = "Day plan", items = emptyList())).also { PlanEditHolder.current = it }
    }
    var planName by remember(edit) { mutableStateOf(edit.plan.name) }
    var tick by remember { mutableIntStateOf(0) }
    val refresh: () -> Unit = { tick += 1 }
    tick

    val goBack: () -> Unit = {
        if (edit.dirty) {
            tempo.sheets.open {
                DiscardDaySheet(tempo.sheets) {
                    PlanEditHolder.current = null
                    tempo.nav.back()
                }
            }
        } else {
            PlanEditHolder.current = null
            tempo.nav.back()
        }
        Unit
    }

    BackHandler { goBack() }

    Column(Modifier.fillMaxSize().statusBarsPadding()) {
        Row(
            Modifier
                .fillMaxWidth()
                .padding(horizontal = Dimens.gutter, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TIconButton("back", "Back", onClick = goBack)
            Text(ISO_DAYS[day - 1], style = TempoType.section, color = LocalTempoColors.current.text, modifier = Modifier.weight(1f).padding(horizontal = 12.dp))
            TButton(
                "Save",
                onClick = {
                    val seed = "pl-${System.currentTimeMillis().toString(36)}"
                    val saved = savePlan(p, edit.plan.copy(name = planName.trim().ifEmpty { edit.plan.name }), day, seed, planName)
                    tempo.store.patchProfile { saved }
                    PlanEditHolder.current = null
                    tempo.toasts.show("calendar", "${ISO_DAYS[day - 1]} planned", "")
                    tempo.nav.back()
                },
                enabled = edit.plan.items.isNotEmpty(),
            )
        }
        YouScrollScreen(Modifier.weight(1f), bigText = state.bigText) {
            TempoLabel("Plan name", modifier = Modifier.padding(top = 0.dp))
            PlanInput(planName, onValue = {
                planName = it
                edit.plan = edit.plan.copy(name = it)
                edit.dirty = true
            }, label = "Plan name")
            for ((i, item) in edit.plan.items.withIndex()) {
                val ex = catalog.getValue(item.id)
                val tags = planItemTags(item, catalog)
                Row(
                    Modifier
                        .fillMaxWidth()
                        .padding(top = 8.dp)
                        .press(onClick = {
                            tempo.sheets.open {
                                PlanTargetSheet(i, edit, p, tempo.sheets, today, catalog) { refresh() }
                            }
                        }, label = ex.name),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    ExerciseThumb(ex.img, ex.muscle)
                    Column(Modifier.weight(1f)) {
                        Text(ex.name, style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            for (t in tags) {
                                Text(
                                    t,
                                    style = TempoType.small,
                                    color = LocalTempoColors.current.text2,
                                    modifier = Modifier
                                        .padding(top = 6.dp)
                                        .background(LocalTempoColors.current.surface2, Shapes.pill)
                                        .padding(horizontal = 12.dp, vertical = 6.dp),
                                )
                            }
                        }
                    }
                    TIcon("chevron", tint = LocalTempoColors.current.muted, size = 20.dp)
                }
            }
            TButton(
                "Add exercise",
                onClick = {
                    tempo.sheets.open {
                        PlanPickerSheet(edit, p, state, refresh, tempo.sheets)
                    }
                },
                soft = true,
                icon = "plus",
                modifier = Modifier.fillMaxWidth().padding(top = 24.dp),
            )
        }
    }
}

@Composable
internal fun AdjustedPlanScreen() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val p = state.me() ?: return
    val today = remember { LocalDate.now() }
    val catalog = remember(state.custom) { exerciseMap(state.custom) }
    val sp = sessionPlan(p, today)
    val changes = hurtChanges(p, today, catalog)
    val title = sp.name.replace(", ", ",\n", false)
    val hurt = p.hurt ?: return
    YouScrollScreen(Modifier.fillMaxSize(), bigText = state.bigText) {
        PlanScreenTop(title, hurtFriendlyLine(p), onBack = { tempo.nav.back() })
        Column(Modifier.padding(top = 28.dp)) {
            for (ch in changes) {
                val from = catalog.getValue(ch.from)
                when (ch.kind) {
                    "kept" -> AdjRow(from.name, "Kept, no change")
                    "swap" -> AdjRow("${from.name} to ${catalog.getValue(ch.to!!).name}", "Swapped, less ${hurt.area.lowercase()} load")
                    else -> AdjRow(from.name, "Removed for now", strikethrough = true)
                }
            }
        }
        Text(
            "Every change can be undone. Your ${hurt.area.lowercase()} sets the pace.",
            style = TempoType.small,
            color = LocalTempoColors.current.muted,
            modifier = Modifier.padding(top = 24.dp),
        )
        TButton("Done", onClick = { tempo.nav.back() }, modifier = Modifier.fillMaxWidth().padding(top = 24.dp))
    }
}