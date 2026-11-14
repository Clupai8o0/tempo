package com.clupai.tempo.ui.screens.workout

import androidx.compose.ui.unit.sp
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.ui.platform.LocalConfiguration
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
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.WorkoutSet
import com.clupai.tempo.domain.number
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoType

@Composable
fun SetRow(
    index: Int,
    set: WorkoutSet,
    weighted: Boolean,
    hold: Boolean,
    holding: Boolean,
    holdLeft: Int,
    isNext: Boolean,
    onAdj: (String, Int) -> Unit,
    onCommitValue: (String, String) -> Unit,
    onDone: () -> Unit,
    onHoldToggle: () -> Unit,
    prPrevious: Double?,
) {
    val c = LocalTempoColors.current
    val focusManager = LocalFocusManager.current
    val tick = {
        focusManager.clearFocus()
        onDone()
    }
    // Prototype: the one next set is accent, done sets are clear with text colour, the rest are surface/muted.
    val checkBg = when {
        set.done -> androidx.compose.ui.graphics.Color.Transparent
        isNext -> c.accent
        else -> c.surface
    }
    val checkFg = when {
        set.done -> c.text
        isNext -> c.onAccent
        else -> c.muted
    }
    if (hold) {
        HoldSetRow(index, set, holding, holdLeft, isNext, checkBg, checkFg, onAdj, onDone, onHoldToggle)
        return
    }
    // Narrow phones (under 375dp, the prototype's media query) stack weight over reps so the check stays on screen.
    val narrow = LocalConfiguration.current.screenWidthDp < 375
    val weight: @Composable (Modifier) -> Unit = { m ->
        ValueStep(
            modifier = m,
            minusLabel = "Less weight",
            plusLabel = "More weight",
            enabled = !set.done && weighted,
            onMinus = { onAdj("w", -1) },
            onPlus = { onAdj("w", 1) },
            editable = weighted && !set.done,
            valueText = if (weighted) number(set.w) else "BW",
            unit = if (weighted) "kg" else "body",
            editKey = "w",
            rawValue = number(set.w),
            onCommit = onCommitValue,
            done = set.done,
            accent = set.pr && set.done,
        )
    }
    val reps: @Composable (Modifier) -> Unit = { m ->
        ValueStep(
            modifier = m,
            minusLabel = "Fewer reps",
            plusLabel = "More reps",
            enabled = !set.done,
            onMinus = { onAdj("r", -1) },
            onPlus = { onAdj("r", 1) },
            editable = !set.done,
            valueText = set.r.toString(),
            unit = "reps",
            editKey = "r",
            rawValue = set.r.toString(),
            onCommit = onCommitValue,
            done = set.done,
            accent = false,
        )
    }
    Column(Modifier.fillMaxWidth()) {
        Row(
            Modifier.fillMaxWidth().padding(bottom = 8.dp).height(IntrinsicSize.Min),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                "${index + 1}",
                style = TempoType.bodyStrong,
                color = if (isNext && !set.done) c.text else c.muted,
                modifier = Modifier.size(18.dp),
                textAlign = TextAlign.Center,
            )
            if (narrow) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    weight(Modifier.fillMaxWidth())
                    reps(Modifier.fillMaxWidth())
                }
            } else {
                weight(Modifier.weight(1f))
                reps(Modifier.weight(1f))
            }
            Box(
                Modifier.width(54.dp).then(if (narrow) Modifier.fillMaxHeight() else Modifier.height(58.dp)).clip(Shapes.md)
                    .background(if (set.done) androidx.compose.ui.graphics.Color.Transparent else checkBg)
                    .press(tick, label = if (set.done) "Set ${index + 1} done, tap to undo" else "Complete set ${index + 1}"),
                contentAlignment = Alignment.Center,
            ) {
                TIcon(if (set.pr) "bolt" else "check", tint = if (set.done) c.text else checkFg, size = 22.dp)
            }
        }
        if (set.pr && set.done && prPrevious != null) {
            Row(
                Modifier.padding(start = 26.dp, top = 0.dp, bottom = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                TIcon("bolt", tint = c.accent, size = 16.dp)
                Text("New best, ${number(set.w)} x ${set.r}", style = TempoType.bodyStrong, color = c.accent)
                Text("was ${number(prPrevious)}", style = TempoType.body, color = c.text2)
            }
        }
    }
}

@Composable
private fun HoldSetRow(
    index: Int,
    set: WorkoutSet,
    holding: Boolean,
    holdLeft: Int,
    isNext: Boolean,
    checkBg: androidx.compose.ui.graphics.Color,
    checkFg: androidx.compose.ui.graphics.Color,
    onAdj: (String, Int) -> Unit,
    onDone: () -> Unit,
    onHoldToggle: () -> Unit,
) {
    val c = LocalTempoColors.current
    val disp = if (holding) holdLeft else set.r
    val stepBg = if (holding) c.accent.copy(alpha = 0.12f) else c.surface
    Row(Modifier.fillMaxWidth().padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("${index + 1}", style = TempoType.bodyStrong, color = if (isNext && !set.done) c.text else c.muted, modifier = Modifier.size(18.dp), textAlign = TextAlign.Center)
        Row(
            Modifier.weight(1f).height(58.dp).clip(Shapes.md).background(stepBg),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(Dimens.tap), contentAlignment = Alignment.Center) {
                TIcon("minus", tint = c.text2, size = 18.dp, modifier = Modifier.press({ onAdj("r", -1) }, enabled = !set.done && !holding, label = "5 seconds less"))
            }
            HintPulse(Modifier.weight(1f)) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("$disp", style = TempoType.section, color = c.text)
                    Text("s", style = TempoType.small, color = c.muted)
                }
            }
            Box(Modifier.size(Dimens.tap), contentAlignment = Alignment.Center) {
                TIcon("plus", tint = c.text2, size = 18.dp, modifier = Modifier.press({ onAdj("r", 1) }, enabled = !set.done && !holding, label = "5 seconds more"))
            }
        }
        Box(
            Modifier.size(width = 54.dp, height = 58.dp).clip(Shapes.md).background(if (set.done) androidx.compose.ui.graphics.Color.Transparent else checkBg)
                .press(onHoldToggle, label = if (holding) "Stop hold" else "Start ${set.r} second hold"),
            contentAlignment = Alignment.Center,
        ) {
            TIcon(if (holding) "pause" else "play", tint = if (set.done) c.text else checkFg, size = 22.dp)
        }
    }
}

@Composable
private fun ValueStep(
    modifier: Modifier,
    minusLabel: String,
    plusLabel: String,
    enabled: Boolean,
    onMinus: () -> Unit,
    onPlus: () -> Unit,
    editable: Boolean,
    valueText: String,
    unit: String,
    editKey: String,
    rawValue: String,
    onCommit: (String, String) -> Unit,
    done: Boolean,
    accent: Boolean,
) {
    val c = LocalTempoColors.current
    var editing by remember { mutableStateOf(false) }
    // The prototype selects the number on open, so typing replaces it.
    var draft by remember(rawValue) { mutableStateOf(TextFieldValue(rawValue, TextRange(0, rawValue.length))) }
    Row(
        modifier.height(58.dp).clip(Shapes.md).background(if (done) androidx.compose.ui.graphics.Color.Transparent else c.surface),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (!done) {
            Box(Modifier.defaultMinSize(minHeight = 58.dp), contentAlignment = Alignment.Center) {
                TIcon("minus", tint = c.text2, size = 18.dp, modifier = Modifier.press(onMinus, enabled = enabled, label = minusLabel).padding(horizontal = 12.dp))
            }
        }
        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
            if (editing && editable) {
                val focus = remember { FocusRequester() }
                var hadFocus by remember { mutableStateOf(false) }
                val commit = {
                    if (editing) {
                        editing = false
                        onCommit(editKey, draft.text)
                    }
                }
                LaunchedEffect(Unit) { focus.requestFocus() }
                BasicTextField(
                    value = draft,
                    onValueChange = { draft = it },
                    keyboardActions = KeyboardActions(onDone = { commit() }),
                    textStyle = TempoType.section.copy(color = c.text, textAlign = TextAlign.Center),
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(
                        keyboardType = if (editKey == "w") KeyboardType.Decimal else KeyboardType.Number,
                        imeAction = ImeAction.Done,
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .focusRequester(focus)
                        .onFocusChanged {
                            if (it.isFocused) {
                                hadFocus = true
                            } else if (hadFocus) {
                                commit()
                            }
                        }
                        .semantics { contentDescription = if (editKey == "w") "Weight in kg" else "Reps" },
                    onTextLayout = {},
                )
            } else if (editable) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    modifier = Modifier
                        .fillMaxWidth()
                        .press({ editing = true; draft = TextFieldValue(rawValue, TextRange(0, rawValue.length)) }, label = "$unit, $valueText, tap to type"),
                ) {
                    StepValue(valueText, if (accent) c.accent else c.text)
                    Text(unit, style = TempoType.small, color = c.muted)
                }
            } else {
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                    StepValue(valueText, c.text2)
                    Text(unit, style = TempoType.small, color = c.muted)
                }
            }
        }
        if (!done) {
            Box(Modifier.defaultMinSize(minHeight = 58.dp), contentAlignment = Alignment.Center) {
                TIcon("plus", tint = c.text2, size = 18.dp, modifier = Modifier.press(onPlus, enabled = enabled, label = plusLabel).padding(horizontal = 12.dp))
            }
        }
    }
}

/** The number in a step. Only ~50dp sit between the two buttons, so "102.5" shrinks to fit on one line. */
@Composable
private fun StepValue(text: String, color: androidx.compose.ui.graphics.Color) {
    val style = TempoType.section
    BasicText(
        text,
        style = style.copy(color = color, textAlign = TextAlign.Center),
        maxLines = 1,
        softWrap = false,
        autoSize = TextAutoSize.StepBased(minFontSize = 12.sp, maxFontSize = style.fontSize, stepSize = 1.sp),
        modifier = Modifier.fillMaxWidth(),
    )
}
