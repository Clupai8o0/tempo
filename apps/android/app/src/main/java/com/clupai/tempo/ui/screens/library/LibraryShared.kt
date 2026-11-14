package com.clupai.tempo.ui.screens.library

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.clupai.tempo.data.Profile
import com.clupai.tempo.data.me
import com.clupai.tempo.domain.ProgressData
import com.clupai.tempo.domain.biggestGain12Week
import com.clupai.tempo.domain.fmtK
import com.clupai.tempo.domain.liftRows12Weeks
import com.clupai.tempo.domain.number
import com.clupai.tempo.data.Exercise
import com.clupai.tempo.ui.Art
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.TButton
import com.clupai.tempo.ui.TIcon
import com.clupai.tempo.ui.Tab
import com.clupai.tempo.ui.press
import com.clupai.tempo.ui.theme.Dimens
import com.clupai.tempo.ui.theme.LocalTempoColors
import com.clupai.tempo.ui.theme.Shapes
import com.clupai.tempo.ui.theme.TempoFonts
import com.clupai.tempo.ui.theme.TempoType
import java.time.LocalDate
import java.time.format.TextStyle
import java.util.Locale

@Composable
internal fun TabScrollColumn(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Column(modifier.padding(Dimens.gutter).padding(bottom = Dimens.dockH + 40.dp)) {
        content()
    }
}

@Composable
internal fun TempoTopBar(title: String, subtitle: String = "") {
    val c = LocalTempoColors.current
    val nav = LocalTempo.current.nav
    val profile = LocalTempo.current.store.state.collectAsState().value.me()
    Column(Modifier.fillMaxWidth().padding(bottom = 28.dp)) {
        Row(
            Modifier.fillMaxWidth().defaultMinSize(minHeight = 48.dp).padding(bottom = 22.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                TIcon("chart", tint = c.accent, size = 26.dp)
                Text("Tempo", color = c.text, style = TempoType.section.copy(fontWeight = FontWeight.SemiBold))
            }
            if (profile != null) {
                Box(
                    Modifier.size(44.dp).press(onClick = { nav.tab = Tab.You }, label = "You").clip(CircleShape).background(c.surface),
                    contentAlignment = Alignment.Center,
                ) {
                    ProfileAvatar(profile, 36.dp)
                }
            }
        }
        Text(title, style = TempoType.title, color = c.text, modifier = Modifier.semantics { heading() })
        if (subtitle.isNotEmpty()) {
            Text(subtitle, style = TempoType.body, color = c.muted, modifier = Modifier.padding(top = 12.dp))
        }
    }
}

@Composable
internal fun ProfileAvatar(p: Profile, size: androidx.compose.ui.unit.Dp) {
    val c = LocalTempoColors.current
    if (p.avatar == "initials") {
        Box(Modifier.size(size).clip(CircleShape).background(c.accent), contentAlignment = Alignment.Center) {
            Text(p.name.take(1).uppercase(), style = TempoType.bodyStrong, color = c.onAccent)
        }
    } else {
        val art = p.avatar.replace('-', '_')
        Box(Modifier.size(size).clip(CircleShape).background(c.surface2), contentAlignment = Alignment.Center) {
            Art(art, modifier = Modifier.size(size))
        }
    }
}

@Composable
internal fun SecHead(title: String, trailing: String = "", action: (@Composable () -> Unit)? = null) {
    val c = LocalTempoColors.current
    Row(
        Modifier.fillMaxWidth().padding(top = 44.dp, bottom = 18.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Bottom,
    ) {
        Text(title, style = TempoType.section, color = c.text)
        when {
            action != null -> action()
            trailing.isNotEmpty() -> Text(trailing, style = TempoType.small, color = c.muted)
        }
    }
}

@Composable
internal fun TextLink(label: String, onClick: () -> Unit) {
    val c = LocalTempoColors.current
  Text(
        label,
        style = TempoType.small.copy(fontWeight = FontWeight.Medium, textDecoration = TextDecoration.Underline),
        color = c.text,
        modifier = Modifier.defaultMinSize(minHeight = Dimens.tap).press(onClick, label = label).padding(vertical = 12.dp),
    )
}

@Composable
internal fun GhostButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, icon: String? = null, danger: Boolean = false, enabled: Boolean = true) {
    val c = LocalTempoColors.current
    val fg = if (danger) c.danger else c.text
    Row(
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 52.dp)
            .clip(Shapes.pill)
            .background(androidx.compose.ui.graphics.Color.Transparent)
            .border(1.5.dp, c.surface3, Shapes.pill)
            .press(onClick, enabled)
            .padding(horizontal = 22.dp, vertical = 14.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) {
            TIcon(icon, tint = if (enabled) fg else c.muted, size = 20.dp)
        }
        Text(text, style = TempoType.bodyStrong, color = if (enabled) fg else c.muted)
    }
}

@Composable
internal fun SheetTitle(text: String) {
    Text(text, style = TempoType.title, color = LocalTempoColors.current.text)
}

@Composable
internal fun SheetMeta(text: String, modifier: Modifier = Modifier) {
    Text(text, style = TempoType.body, color = LocalTempoColors.current.muted, modifier = modifier.padding(top = 8.dp))
}

@Composable
internal fun FieldLabel(text: String, modifier: Modifier = Modifier) {
    Text(text, style = TempoType.small.copy(fontWeight = FontWeight.SemiBold), color = LocalTempoColors.current.text, modifier = modifier.padding(top = 20.dp, bottom = 10.dp))
}

@Composable
internal fun ProgressStatement(data: ProgressData, p: Profile, today: LocalDate, catalog: Map<String, Exercise>, locale: Locale = Locale.getDefault()) {
    val c = LocalTempoColors.current
    val text = buildProgressStatement(data, p, today, catalog, locale, c.text, c.muted)
    Text(text, style = TempoType.title.copy(fontWeight = FontWeight.Medium, color = c.muted, lineHeight = TempoType.title.lineHeight * 0.9f))
}

private fun buildProgressStatement(
    data: ProgressData,
    p: Profile,
    today: LocalDate,
    catalog: Map<String, Exercise>,
    locale: Locale,
    emphasis: androidx.compose.ui.graphics.Color,
    muted: androidx.compose.ui.graphics.Color,
): AnnotatedString {
    if (p.history.isEmpty()) {
        return AnnotatedString(data.statement)
    }
    val gain = biggestGain12Week(p, today, catalog)
    if (gain != null) {
        val first = liftRows12Weeks(p, gain.id, today).first { !it.h.quiet }
        val month = LocalDate.parse(first.date).month.getDisplayName(TextStyle.FULL, locale)
        val bold1 = "${gain.name} is up ${number(gain.gain)} kg"
        return buildAnnotatedString {
            pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
            append(bold1)
            pop()
            withStyle(SpanStyle(color = muted)) {
                append(" since $month. You trained in ")
            }
            pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
            append("${data.weeksTrained} of the last 12 weeks.")
            pop()
        }
    }
    if (data.month.sessions > 0) {
        val sess = "${data.month.sessions} session${if (data.month.sessions == 1) "" else "s"}"
        val vol = "${fmtK(data.month.volume)} kg"
        return buildAnnotatedString {
            pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
            append(sess)
            pop()
            withStyle(SpanStyle(color = muted)) {
                append(" and ")
            }
            pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
            append(vol)
            pop()
            withStyle(SpanStyle(color = muted)) {
                append(" moved in the last 30 days. You trained in ")
            }
            pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
            append("${data.weeksTrained} of the last 12 weeks.")
            pop()
        }
    }
    return buildAnnotatedString {
        pushStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = emphasis))
        append("Nothing logged yet.")
        pop()
        withStyle(SpanStyle(color = muted)) {
            append(" Finish one workout and this page starts filling in.")
        }
    }
}

internal fun artName(img: String?): String? = img?.replace('-', '_')