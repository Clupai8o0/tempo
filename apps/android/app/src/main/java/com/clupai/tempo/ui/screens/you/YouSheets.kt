package com.clupai.tempo.ui.screens.you

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.clupai.tempo.data.AppState
import com.clupai.tempo.data.Profile
import com.clupai.tempo.data.TempoStore
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.ISO_DAYS
import com.clupai.tempo.domain.MILESTONES
import com.clupai.tempo.domain.MUSCLES
import com.clupai.tempo.domain.addPlanExercise
import com.clupai.tempo.domain.applyHurt
import com.clupai.tempo.domain.assignPlanDay
import com.clupai.tempo.domain.clearHurt
import com.clupai.tempo.domain.deleteProfile
import com.clupai.tempo.domain.endBreak
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.fmtDate
import com.clupai.tempo.domain.fmtK
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.hurtActive
import com.clupai.tempo.domain.lastLift
import com.clupai.tempo.domain.lastWeekStats
import com.clupai.tempo.domain.milestoneLeft
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.onBreak
import com.clupai.tempo.domain.planPickerChoices
import com.clupai.tempo.domain.removePin
import com.clupai.tempo.domain.removePlanExercise
import com.clupai.tempo.domain.setWeekGoal
import com.clupai.tempo.domain.stepPlanTarget
import com.clupai.tempo.domain.takeBreak
import com.clupai.tempo.ui.Nav
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.Sheets
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.Toasts
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate

@Composable
internal fun PlanDaySheet(day: Int, store: TempoStore, sheets: Sheets, nav: Nav) {
    val state by store.state.collectAsState()
    val p = state.me() ?: return
    val cur = p.week[day.toString()]
    SheetTitle(ISO_DAYS[day - 1])
    TempoLabel("Plan", modifier = Modifier.padding(top = 12.dp))
    OptRow {
        for (pl in p.plans) {
            OptChip(pl.name, cur == pl.id, onClick = {
                store.patchProfile { assignPlanDay(it, day, pl.id) }
                sheets.close()
            })
        }
        OptChip("Rest", cur.isNullOrEmpty(), onClick = {
            store.patchProfile { assignPlanDay(it, day, null) }
            sheets.close()
        })
    }
    TButton(
        "Build a new day",
        onClick = {
            sheets.close()
            PlanEditHolder.current = EditPlanState(day, com.clupai.tempo.data.Plan(name = "Day plan", items = emptyList(), id = null))
            nav.go(Screen.DayEdit(day), NavKind.Forward)
        },
        soft = true,
        modifier = Modifier.fillMaxWidth().padding(top = 20.dp),
    )
}

@Composable
internal fun PlanTargetSheet(
    index: Int,
    edit: EditPlanState,
    p: Profile,
    sheets: Sheets,
    today: LocalDate,
    catalog: Map<String, com.clupai.tempo.data.Exercise>,
    onRefresh: () -> Unit,
) {
    val epoch = edit.sheetEpoch.intValue
    val item = edit.plan.items.getOrNull(index) ?: return
    epoch
    val ex = catalog.getValue(item.id)
    val reps = item.reps ?: ex.reps
    val w = item.w ?: (if (ex.base > 0) p.bests[item.id] ?: ex.base else 0.0)
    val ll = lastLift(p, item.id)
    val best = if (ex.base > 0) number(p.bests[item.id] ?: ex.base) else null
    val hint = buildString {
        if (ll != null) {
            append("Last time ")
            append(fmtSets(item.id, ll.sets, catalog))
            append('.')
        }
        if (best != null) {
            if (isNotEmpty()) {
                append(' ')
            }
            append("Best ")
            append(best)
            append('.')
        }
    }
    edit.targetIndex = index
    SheetTitle(ex.name)
    Row(Modifier.fillMaxWidth().padding(vertical = 22.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        if (!ex.hold) {
            TargetStep("Less weight", w, "kg", onMinus = { bumpTarget(edit, p, catalog, index, "w", -1); onRefresh() }, onPlus = { bumpTarget(edit, p, catalog, index, "w", 1); onRefresh() })
        }
        TargetStep("Fewer sets", item.sets.toDouble(), "sets", onMinus = { bumpTarget(edit, p, catalog, index, "sets", -1); onRefresh() }, onPlus = { bumpTarget(edit, p, catalog, index, "sets", 1); onRefresh() })
        val repUnit = if (ex.hold) "sec" else "reps"
        val repVal = reps.toDouble()
        TargetStep("Fewer $repUnit", repVal, repUnit, onMinus = { bumpTarget(edit, p, catalog, index, "reps", -1); onRefresh() }, onPlus = { bumpTarget(edit, p, catalog, index, "reps", 1); onRefresh() })
    }
    if (hint.isNotEmpty()) {
        Text(hint, style = TempoType.small, color = LocalTempoColors.current.muted, modifier = Modifier.padding(bottom = 8.dp))
    }
    TButton("Save", onClick = {
        edit.dirty = true
        edit.targetIndex = null
        sheets.close()
    }, modifier = Modifier.fillMaxWidth())
    TButton(
        "Remove",
        onClick = {
            edit.plan = removePlanExercise(edit.plan, index)
            edit.dirty = true
            edit.targetIndex = null
            sheets.close()
            onRefresh()
        },
        soft = true,
        modifier = Modifier.fillMaxWidth().padding(top = 10.dp),
    )
}

private fun bumpTarget(edit: EditPlanState, p: Profile, catalog: Map<String, com.clupai.tempo.data.Exercise>, index: Int, key: String, delta: Int) {
    val items = edit.plan.items.toMutableList()
    items[index] = stepPlanTarget(p, items[index], key, delta, catalog)
    edit.plan = edit.plan.copy(items = items)
    edit.dirty = true
    edit.bumpSheet()
}

@Composable
private fun RowScope.TargetStep(minusLabel: String, value: Double, unit: String, onMinus: () -> Unit, onPlus: () -> Unit) {
    val c = LocalTempoColors.current
    val show = if (value % 1.0 == 0.0) value.toInt().toString() else number(value)
    Column(Modifier.weight(1f).height(72.dp).background(c.surface2, Shapes.md), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
            TIconButton("minus", minusLabel, onMinus, Modifier.size(36.dp))
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(show, style = TempoType.mono, color = c.text)
                Text(unit, style = TextStyle(fontFamily = TempoFonts.sans, fontSize = 12.sp), color = c.muted)
            }
            TIconButton("plus", minusLabel.replace("Less", "More").replace("Fewer", "More"), onPlus, Modifier.size(36.dp))
        }
    }
}

@Composable
internal fun PlanPickerSheet(edit: EditPlanState, p: Profile, state: AppState, onRefresh: () -> Unit, sheets: Sheets) {
    val epoch = edit.sheetEpoch.intValue
    epoch
    var pick by remember { mutableStateOf(edit.pick) }
    SheetTitle("Add exercise")
    Row(
        Modifier
            .fillMaxWidth()
            .padding(vertical = 10.dp)
            .background(LocalTempoColors.current.surface2, Shapes.md)
            .padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        TIcon("search", size = 20.dp)
        PlanInput(pick.query, onValue = {
            pick = pick.copy(query = it)
            edit.pick = pick
            onRefresh()
        }, label = "Search exercises")
    }
    OptRow {
        for (m in MUSCLES) {
            OptChip(m, pick.filter == m, onClick = {
                pick = pick.copy(filter = m)
                edit.pick = pick
                onRefresh()
            })
        }
    }
    val catalog = exerciseMap(state.custom)
    val choices = planPickerChoices(edit.plan, pick.filter, pick.query, state.custom)
    if (choices.isEmpty()) {
        Text("Nothing matches.", style = TempoType.body, color = LocalTempoColors.current.muted, modifier = Modifier.padding(top = 14.dp))
    } else {
        Column(Modifier.padding(top = 14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            for (ch in choices) {
                val e = ch.exercise
                val sub = if (ch.added) "Added" else "${e.muscle}, ${e.equip.lowercase()}"
                Row(
                    Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = Dimens.tap)
                        .press(onClick = {
                            if (!ch.added) {
                                edit.plan = addPlanExercise(p, edit.plan, e.id, catalog)
                                edit.dirty = true
                                edit.bumpSheet()
                                onRefresh()
                            }
                        }, enabled = !ch.added, label = if (ch.added) "${e.name}, added" else "Add ${e.name}"),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    ExerciseThumb(e.img, e.muscle)
                    Column(Modifier.weight(1f)) {
                        Text(e.name, style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
                        Text(sub, style = TempoType.small, color = LocalTempoColors.current.muted)
                    }
                    TIcon(if (ch.added) "check" else "plus", tint = if (ch.added) LocalTempoColors.current.accent else LocalTempoColors.current.text, size = 20.dp)
                }
            }
        }
    }
    TButton("Done", onClick = { sheets.close() }, modifier = Modifier.fillMaxWidth().padding(top = 20.dp))
}

@Composable
internal fun HurtSheet(store: TempoStore, sheets: Sheets, nav: Nav, today: LocalDate) {
    val state by store.state.collectAsState()
    val p = state.me() ?: return
    val areas = listOf("Neck", "Shoulder", "Elbow", "Wrist", "Back", "Hip", "Knee", "Ankle")
    val lengths = listOf("Today" to "today", "This week" to "week", "2 weeks" to "2w", "Not sure" to "unsure")
    var draft by remember {
        mutableStateOf(
            HurtDraft(
                area = if (hurtActive(p, today)) p.hurt?.area else null,
                len = "2w",
            ),
        )
    }
    SheetTitle("What hurts?")
    OptRow {
        for (a in areas) {
            OptChip(a, draft.area == a, onClick = { draft = draft.copy(area = a) })
        }
    }
    TempoLabel("For how long?")
    OptRow {
        for ((lbl, v) in lengths) {
            OptChip(lbl, draft.len == v, onClick = { draft = draft.copy(len = v) })
        }
    }
    Text(
        "Tempo is not medical advice. If it is sharp or getting worse, see a professional.",
        style = TempoType.small,
        color = LocalTempoColors.current.muted,
        modifier = Modifier.padding(top = 14.dp),
    )
    TButton(
        "Adjust my plan",
        onClick = {
            val area = draft.area ?: return@TButton
            store.patchProfile { applyHurt(it, area, draft.len, today) }
            sheets.close()
            nav.go(Screen.Adjusted, NavKind.Forward)
        },
        enabled = draft.area != null,
        modifier = Modifier.fillMaxWidth().padding(top = 20.dp),
    )
    if (hurtActive(p, today)) {
        TButton("It is better now", onClick = {
            store.patchProfile { clearHurt(it) }
            sheets.close()
        }, soft = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
    }
}

private data class HurtDraft(val area: String?, val len: String)

@Composable
internal fun BreakSheet(store: TempoStore, sheets: Sheets, toasts: Toasts, today: LocalDate) {
    val state by store.state.collectAsState()
    val p = state.me() ?: return
    if (onBreak(p, today)) {
        val until = p.brk?.until ?: return
        SheetTitle("Take a break")
        SheetMeta("On a break until ${fmtDate(until)}.")
        TButton("End break early", onClick = {
            store.patchProfile { endBreak(it) }
            sheets.close()
            toasts.show("check", "Welcome back", "")
        }, modifier = Modifier.fillMaxWidth().padding(top = 20.dp))
        return
    }
    var days by remember { mutableIntStateOf(14) }
    SheetTitle("Take a break")
    TempoLabel("How long", modifier = Modifier.padding(top = 8.dp))
    OptRow {
        for ((lbl, d) in listOf("1 week" to 7, "2 weeks" to 14, "4 weeks" to 28)) {
            OptChip(lbl, days == d, onClick = { days = d })
        }
    }
    Text("Your week goal pauses. Your history stays.", style = TempoType.small, color = LocalTempoColors.current.muted, modifier = Modifier.padding(top = 14.dp))
    TButton("Start break", onClick = {
        store.patchProfile { takeBreak(it, days, today) }
        sheets.close()
        toasts.show("pause", "Enjoy the rest", "")
    }, modifier = Modifier.fillMaxWidth().padding(top = 20.dp))
}

@Composable
internal fun DiscardDaySheet(sheets: Sheets, onDiscard: () -> Unit) {
    SheetTitle("Discard this day?")
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        TButton("Discard", onClick = {
            sheets.close()
            onDiscard()
        }, soft = true, modifier = Modifier.fillMaxWidth())
        TButton("Keep editing", onClick = { sheets.close() }, modifier = Modifier.fillMaxWidth())
    }
}

@Composable
internal fun DeleteProfileSheet(store: TempoStore, sheets: Sheets, nav: Nav) {
    val state by store.state.collectAsState()
    val p = state.me() ?: return
    val c = LocalTempoColors.current
    SheetTitle("Delete ${p.name}'s profile?")
    SheetMeta("This removes ${p.name}'s history from this phone. It cannot be undone.")
    Box(
        Modifier
            .fillMaxWidth()
            .padding(top = 20.dp)
            .background(c.danger, Shapes.pill)
            .press(onClick = {
                val id = p.id
                store.update { deleteProfile(it, id) }
                sheets.close()
                if (store.state.value.profiles.isNotEmpty()) {
                    nav.reset(Screen.Who, NavKind.Fade)
                } else {
                    nav.reset(Screen.Welcome, NavKind.Fade)
                }
            }, label = "Delete profile"),
        contentAlignment = Alignment.Center,
    ) {
        Text("Delete", style = TempoType.bodyStrong, color = c.onAccent, modifier = Modifier.padding(vertical = 14.dp))
    }
    TButton("Keep", onClick = { sheets.close() }, soft = true, modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
}

@Composable
internal fun PinsSheet(store: TempoStore, sheets: Sheets, toasts: Toasts) {
    val state by store.state.collectAsState()
    val locked = state.profiles.filter { !it.pin.isNullOrEmpty() && it.id != state.owner }
    SheetTitle("PINs")
    SheetMeta("Removing a PIN opens that profile with one tap.")
    if (locked.isEmpty()) {
        SheetMeta("No one else has a PIN.", modifier = Modifier.padding(top = 16.dp))
    } else {
        Column(Modifier.padding(top = 16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            for (x in locked) {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .defaultMinSize(minHeight = Dimens.tap)
                        .press(onClick = {
                            store.update { removePin(it, x.id) }
                            toasts.show("check", "${x.name}'s PIN removed", "")
                        }, label = "Remove PIN for ${x.name}"),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    ProfileAvatar(x)
                    Column(Modifier.weight(1f)) {
                        Text(x.name, style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
                        Text("Remove PIN", style = TempoType.small, color = LocalTempoColors.current.muted)
                    }
                    TIcon("chevron", tint = LocalTempoColors.current.muted, size = 20.dp)
                }
            }
        }
    }
    SheetDone { sheets.close() }
}

@Composable
internal fun WeekGoalSheet(store: TempoStore, sheets: Sheets, today: LocalDate) {
    val state by store.state.collectAsState()
    val p = state.me() ?: return
    SheetTitle("Your week goal")
    SheetMeta("Resets every Monday. Changing it never resets your record.")
    TempoLabel("Days a week", modifier = Modifier.padding(top = 8.dp))
    OptRow {
        for (n in 1..7) {
            OptChip(n.toString(), p.weekGoal == n, onClick = {
                store.patchProfile { setWeekGoal(it, n, today) }
            })
        }
    }
    WeekGoalLine(p, today)
    SheetDone { sheets.close() }
}

@Composable
internal fun MilestoneSheet(id: String, p: Profile, sheets: Sheets) {
    val m = MILESTONES.firstOrNull { it.id == id } ?: return
    val got = id in p.milestones
    val haptic = rememberHaptic()
    LaunchedEffect(id) {
        if (got) {
            haptic(true)
        }
    }
    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
        MedalIcon(m.icon, large = true)
        SheetTitle(m.name)
        Text(m.how, style = TempoType.body, color = LocalTempoColors.current.muted)
        Row(Modifier.padding(top = 14.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            TIcon(if (got) "check" else "lock", size = 18.dp)
            Text(if (got) "Earned" else milestoneLeft(m, p), style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
        }
    }
}

@Composable
private fun MedalIcon(name: String, large: Boolean = false) {
    Box(
        Modifier
            .size(if (large) 56.dp else 44.dp)
            .background(LocalTempoColors.current.surface2, Shapes.md),
        contentAlignment = Alignment.Center,
    ) {
        TIcon(name, size = if (large) 28.dp else 22.dp)
    }
}

@Composable
internal fun MilestonesSheet(p: Profile, sheets: Sheets, onPick: (String) -> Unit) {
    SheetTitle("Milestones")
    SheetMeta("Firsts and keeping at it.")
    LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.height(360.dp).padding(top = 12.dp)) {
        items(MILESTONES) { m ->
            val got = m.id in p.milestones
            Row(
                Modifier
                    .fillMaxWidth()
                    .press(onClick = { onPick(m.id) }, label = m.name),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                MedalIcon(m.icon)
                Column(Modifier.weight(1f)) {
                    Text(m.name, style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
                    Text(if (got) "Earned" else milestoneLeft(m, p), style = TempoType.small, color = LocalTempoColors.current.muted)
                }
            }
        }
    }
}

@Composable
internal fun ReceiptSheet(p: Profile, today: LocalDate, sheets: Sheets, toasts: Toasts) {
    val r = lastWeekStats(p, today)
    val bestLine = if (r.best != null) "Had a new best" else "No new bests"
    val hrs = r.mins / 60
    val time = buildString {
        if (hrs > 0) {
            append("$hrs h ")
        }
        append("${r.mins % 60} min")
    }
    val c = LocalTempoColors.current
    Column(Modifier.fillMaxWidth().background(c.surface2, Shapes.xl).padding(20.dp)) {
        Text("Week of ${r.label}", style = TempoType.small, color = c.muted)
        Text("Your week", style = TempoType.title, color = c.text, modifier = Modifier.padding(top = 6.dp))
        ReceiptRow("Days trained", "${r.days} of ${r.goal}")
        ReceiptRow("Sets", r.sets.toString())
        ReceiptRow("Volume", "${fmtK(r.volume)} kg")
        ReceiptRow("Time", time)
        ReceiptRow("Best", bestLine)
    }
    Text(
        "${if (r.days >= r.goal) "Goal met." else "A short week still counts."} Trained in ${r.w12} of the last 12 weeks.",
        style = TempoType.small,
        color = c.muted,
        modifier = Modifier.padding(top = 14.dp),
    )
    TButton("Save as image", onClick = {
        toasts.show("calendar", "Not in the prototype", "The app will save this card as an image.")
    }, soft = true, modifier = Modifier.fillMaxWidth().padding(top = 12.dp))
    SheetDone { sheets.close() }
}

@Composable
private fun ReceiptRow(label: String, value: String) {
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, style = TempoType.body, color = LocalTempoColors.current.muted)
        Text(value, style = TempoType.bodyStrong, color = LocalTempoColors.current.text)
    }
}

@Composable
internal fun ResetAskSheet(store: TempoStore, sheets: Sheets, nav: Nav) {
    SheetTitle("Reset everything?")
    Text("Every profile, workout and plan on this phone goes. This can't be undone.", style = TempoType.body, color = LocalTempoColors.current.muted)
    Row(Modifier.padding(top = 16.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        TButton("Reset", onClick = {
            store.reset()
            sheets.close()
            nav.reset(Screen.Welcome, NavKind.Fade)
        }, soft = true, modifier = Modifier.weight(1f))
        TButton("Keep my data", onClick = { sheets.close() }, modifier = Modifier.weight(1f))
    }
}