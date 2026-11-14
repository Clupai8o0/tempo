package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen

// Piece 5: You tab, week planner, day editor, adjusted day.

@Composable
fun YouTab() {
    val nav = LocalTempo.current.nav
    Placeholder("You", "Piece 5.", "Plan my week" to { nav.go(Screen.Week) })
}

@Composable
fun WeekScreen() {
    val nav = LocalTempo.current.nav
    Placeholder("Your week", "Piece 5.", "Edit Monday" to { nav.go(Screen.DayEdit(0)) })
}

@Composable
fun DayEditScreen(day: Int) {
    Placeholder("Day ${day + 1}", "Piece 5.")
}

@Composable
fun AdjustedScreen() {
    Placeholder("Adjusted", "Piece 5.")
}
