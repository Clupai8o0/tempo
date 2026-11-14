package com.clupai.tempo.ui.screens.workout

import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.foundation.layout.heightIn
import android.media.AudioManager
import android.media.ToneGenerator
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.Workout
import com.clupai.tempo.data.WorkoutBlock
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.PersonalRecord
import com.clupai.tempo.domain.advanceHold
import com.clupai.tempo.domain.applyWkSwap
import com.clupai.tempo.domain.addWorkoutExercise
import com.clupai.tempo.domain.blockHint
import com.clupai.tempo.domain.completeSet
import com.clupai.tempo.domain.exerciseMap
import com.clupai.tempo.domain.finishWorkout
import com.clupai.tempo.domain.fmtSets
import com.clupai.tempo.domain.lastLift
import com.clupai.tempo.domain.leaveWorkout
import com.clupai.tempo.domain.number
import com.clupai.tempo.domain.planLine
import com.clupai.tempo.domain.revealNextSet
import com.clupai.tempo.domain.sessionPlan
import com.clupai.tempo.domain.setWorkoutValue
import com.clupai.tempo.domain.startHoldCountdown
import com.clupai.tempo.domain.stopHoldEarly
import com.clupai.tempo.domain.stopHold
import com.clupai.tempo.domain.adjustWorkoutValue
import com.clupai.tempo.domain.workoutProgress
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.TIconButton
import com.clupai.tempo.ui.rememberHaptic
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType
import kotlinx.coroutines.delay
import java.time.LocalDate

@Composable
fun WorkoutScreenContent() {
    val tempo = LocalTempo.current
    val state by tempo.store.state.collectAsState()
    val w = state.workout
    val p = state.me()
    val today = rememberToday()
    val hour = rememberHour()
    val haptic = rememberHaptic()
    val rest = rememberRestController()
    val listState = rememberLazyListState()
    val context = LocalContext.current
    val tone = remember { ToneGenerator(AudioManager.STREAM_NOTIFICATION, 70) }
    DisposableEffect(Unit) {
        onDispose { tone.release() }
    }
    if (w == null || p == null) {
        LaunchedEffect(Unit) {
            tempo.nav.leave(Screen.Workout)
        }
        return
    }
    BackHandler {
        tempo.sheets.open {
            LeaveWorkoutSheet(
                onLeave = {
                    tempo.sheets.close()
                    rest.stop()
                    tempo.store.update { leaveWorkout(it) }
                    tempo.nav.back()
                },
                onKeep = { tempo.sheets.close() },
            )
        }
    }
    val catalog = exerciseMap(state.custom)
    val progress = workoutProgress(w)
    val nextLoc = remember(w) { revealNextSet(w) }
    var scrollNonce by remember { mutableIntStateOf(0) }
    WorkoutScale(state.bigText) {
        val c = LocalTempoColors.current
        LaunchedEffect(w.hold) {
            if (w.hold == null) {
                return@LaunchedEffect
            }
            while (true) {
                val current = tempo.store.state.value
                if (current.workout?.hold == null) {
                    break
                }
                val result = advanceHold(current, today, System.currentTimeMillis())
                tempo.store.update { result.state }
                if (result.state.workout?.hold == null) {
                    if (result.restSeconds != null || result.newPrs.isNotEmpty() || result.undone) {
                        onSetDone(tempo, haptic, result, rest, today) { scrollNonce++ }
                    }
                    break
                }
                delay(250)
            }
        }
        LaunchedEffect(scrollNonce, rest.active, nextLoc) {
            if (rest.active && nextLoc != null) {
                val idx = blockStartIndex(w, nextLoc.block) + nextLoc.set + 1
                listState.animateScrollToItem(idx.coerceAtMost(listState.layoutInfo.totalItemsCount - 1))
            }
        }
        Box(Modifier.fillMaxSize().statusBarsPadding()) {
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize().padding(horizontal = Dimens.gutter),
                contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = 260.dp),
            ) {
                item {
                    WorkoutTopBar(w, p, today, onLeave = {
                        tempo.sheets.open {
                            LeaveWorkoutSheet(
                                onLeave = {
                                    tempo.sheets.close()
                                    rest.stop()
                                    tempo.store.update { leaveWorkout(it) }
                                    tempo.nav.back()
                                },
                                onKeep = { tempo.sheets.close() },
                            )
                        }
                    })
                }
                w.blocks.forEachIndexed { bi, block ->
                    item(key = "block-$bi") {
                        WorkoutBlockHeader(
                            block,
                            bi,
                            w,
                            p,
                            today,
                            catalog,
                            onSwap = {
                                tempo.sheets.open {
                                    WorkoutSwapSheet(bi, state, p, today, onSwap = { id ->
                                        tempo.store.update { applyWkSwap(it, bi, id, today) }
                                        tempo.sheets.close()
                                        tempo.toasts.show("swap", "Swapped to ${catalog.getValue(id).name}", "")
                                    }, onClose = { tempo.sheets.close() })
                                }
                            },
                            onExercise = {
                                tempo.sheets.open {
                                    ExerciseSheet(block.id, p, state.custom, bi, onSwapFromSheet = {
                                        tempo.sheets.close()
                                        tempo.sheets.open {
                                            WorkoutSwapSheet(bi, state, p, today, onSwap = { id ->
                                                tempo.store.update { applyWkSwap(it, bi, id, today) }
                                                tempo.sheets.close()
                                                tempo.toasts.show("swap", "Swapped to ${catalog.getValue(id).name}", "")
                                            }, onClose = { tempo.sheets.close() })
                                        }
                                    }, onAddToday = null, onLift = null, onSwapPick = null)
                                }
                            },
                        )
                    }
                    val firstOpen = w.blocks.withIndex().firstOrNull { (_, b) -> b.sets.any { !it.done } }?.let { it.index == bi }
                    block.sets.forEachIndexed { si, set ->
                        item(key = "set-$bi-$si") {
                            val holding = w.hold?.bi == bi && w.hold.si == si
                            // By index: sets with the same numbers are equal as data, so `==` lit every one.
                            val isNext = firstOpen == true && si == block.sets.indexOfFirst { !it.done }
                            val prevBest = w.prevBests[block.id]
                            SetRow(
                                si,
                                set,
                                catalog.getValue(block.id).base > 0,
                                catalog.getValue(block.id).hold,
                                holding,
                                w.hold?.left ?: set.r,
                                isNext,
                                onAdj = { k, d -> tempo.store.update { adjustWorkoutValue(it, bi, si, k, d) } },
                                onCommitValue = { k, raw -> tempo.store.update { setWorkoutValue(it, bi, si, k, raw) } },
                                onDone = {
                                    val result = completeSet(tempo.store.state.value, bi, si, today)
                                    onSetDone(tempo, haptic, result, rest, today) { scrollNonce++ }
                                },
                                onHoldToggle = {
                                    if (holding) {
                                        val result = stopHoldEarly(tempo.store.state.value, bi, si, today, System.currentTimeMillis())
                                        onSetDone(tempo, haptic, result, rest, today) { scrollNonce++ }
                                    } else if (!set.done) {
                                        tempo.store.update { startHoldCountdown(it, bi, si, System.currentTimeMillis()) }
                                    }
                                },
                                prPrevious = if (set.pr) prevBest else null,
                            )
                        }
                    }
                }
                item {
                    TButton("Add exercise", {
                        tempo.sheets.open {
                            WorkoutAddSheet(state, onAdd = { id ->
                                tempo.store.update { addWorkoutExercise(it, id, today) }
                                tempo.sheets.close()
                            })
                        }
                    }, Modifier.fillMaxWidth().padding(top = 8.dp), soft = true, icon = "plus")
                }
            }
            RestPill(
                rest,
                onDone = {
                    if (state.restSound) {
                        tone.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
                    }
                    haptic(true)
                    tempo.toasts.show("bell", "Rest done", "Next set when you're ready")
                },
                modifier = Modifier.align(Alignment.BottomCenter).offset(y = (-100).dp).navigationBarsPadding(),
            )
            TButton(
                progress.buttonLabel,
                {
                    if (progress.needsConfirmation) {
                        tempo.sheets.open {
                            FinishConfirmSheet(progress, onFinish = {
                                tempo.sheets.close()
                                rest.stop()
                                tempo.store.update { finishWorkout(it, today, System.currentTimeMillis(), hour) }
                                tempo.nav.replace(Screen.Summary)
                            }, onKeep = { tempo.sheets.close() })
                        }
                    } else if (progress.canFinish) {
                        rest.stop()
                        tempo.store.update { s -> stopHold(s).let { finishWorkout(it, today, System.currentTimeMillis(), hour) } }
                        tempo.nav.replace(Screen.Summary)
                    }
                },
                enabled = progress.canFinish,
                modifier = Modifier.align(Alignment.BottomCenter).fillMaxWidth().navigationBarsPadding().padding(Dimens.gutter),
            )
        }
    }
}

private fun onSetDone(
    tempo: com.clupai.tempo.ui.Tempo,
    haptic: (Boolean) -> Unit,
    result: com.clupai.tempo.domain.WorkoutResult,
    rest: RestController,
    today: LocalDate,
    bumpScroll: () -> Unit,
) {
    tempo.store.update { result.state }
    haptic(result.newPrs.isNotEmpty())
    result.newPrs.firstOrNull()?.let { pr ->
        val cat = exerciseMap(result.state.custom)
        showPrToast(tempo, pr, cat)
    }
    if (!result.undone && result.restSeconds != null) {
        rest.start(result.restSeconds)
        bumpScroll()
    } else if (result.undone) {
        rest.stop()
    }
}

private fun showPrToast(tempo: com.clupai.tempo.ui.Tempo, pr: PersonalRecord, catalog: Map<String, com.clupai.tempo.data.Exercise>) {
    val name = catalog[pr.id]?.name ?: pr.id
    tempo.toasts.show("bolt", "New best: $name", "${number(pr.w)} kg")
}

@Composable
private fun WorkoutTopBar(w: Workout, p: com.clupai.tempo.data.Profile, today: LocalDate, onLeave: () -> Unit) {
    val c = LocalTempoColors.current
    var elapsed by remember { mutableLongStateOf(0L) }
    LaunchedEffect(w.started) {
        while (true) {
            elapsed = ((System.currentTimeMillis() - w.started) / 1000).coerceAtLeast(0)
            delay(1000)
        }
    }
    val mm = (elapsed / 60).toInt()
    val ss = (elapsed % 60).toInt()
    Row(
        Modifier.fillMaxWidth().background(c.bg).padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        TIconButton("x", "Leave workout", onLeave)
        Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(sessionPlan(p, today).name, style = TempoType.small, color = c.muted)
            Text("${mm.toString().padStart(2, '0')}:${ss.toString().padStart(2, '0')}", style = TempoType.mono, color = c.text)
        }
        Spacer(Modifier.width(Dimens.tap))
    }
}

@Composable
private fun WorkoutBlockHeader(
    block: WorkoutBlock,
    bi: Int,
    w: Workout,
    p: com.clupai.tempo.data.Profile,
    today: LocalDate,
    catalog: Map<String, com.clupai.tempo.data.Exercise>,
    onSwap: () -> Unit,
    onExercise: () -> Unit,
) {
    val e = catalog.getValue(block.id)
    val c = LocalTempoColors.current
    val prSet = block.sets.lastOrNull { it.done && it.pr }
    val hint = if (prSet != null) {
        "New best: ${number(prSet.w)} kg. Nice work."
    } else {
        blockHint(p, w, block, catalog)
    }
    Column(Modifier.fillMaxWidth().padding(top = 32.dp)) {
        // Under 375dp the Swap button sits below the text, so the name keeps room and never splits mid-word.
        val narrow = LocalConfiguration.current.screenWidthDp < 375
        val swap: @Composable (Modifier) -> Unit = { m ->
            Box(m.defaultMinSize(minHeight = Dimens.tap).clip(Shapes.pill).background(c.surface).press(onSwap, label = "Swap ${e.name}").padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
                Text("Swap", style = TempoType.bodyStrong, color = c.text2)
            }
        }
        // .block-h: 12px gap, min-height 96px, 18px under it.
        Row(
            Modifier.fillMaxWidth().heightIn(min = 96.dp).padding(bottom = 18.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.Bottom,
        ) {
            Column(Modifier.weight(1f)) {
                Text(e.name, style = TempoType.title, color = c.text, modifier = Modifier.press(onExercise, label = "${e.name} details"))
                Text(
                    planLine(block.id, block.sets.size, p, today, com.clupai.tempo.data.PlanItem(block.id, block.sets.size), catalog),
                    style = TempoType.body,
                    color = c.text2,
                    modifier = Modifier.padding(top = 4.dp),
                )
                lastLift(p, block.id)?.let { ll ->
                    Text("Last time ${fmtSets(block.id, ll.sets, catalog)}", style = TempoType.body, color = c.text2, modifier = Modifier.padding(top = 4.dp))
                }
                Text(hint, style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 6.dp))
                if (narrow) {
                    swap(Modifier.padding(top = 12.dp))
                }
            }
            if (!narrow) {
                swap(Modifier)
            }
            val key = artKey(e.img)
            if (key != null) {
                Art(key, Modifier.width(92.dp).height(96.dp), scale = ContentScale.Fit)
            }
        }
    }
}

private fun blockStartIndex(w: Workout, blockIndex: Int): Int {
    var n = 1
    for (i in 0 until blockIndex) {
        n += 1 + w.blocks[i].sets.size
    }
    return n
}