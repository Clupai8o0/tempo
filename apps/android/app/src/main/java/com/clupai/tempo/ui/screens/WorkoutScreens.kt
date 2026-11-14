package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen

// Piece 3: home tab, preview, workout, summary.

@Composable
fun HomeTab() {
    val nav = LocalTempo.current.nav
    Placeholder("Today", "Home tab. Piece 3.", "Start workout" to { nav.go(Screen.Preview) })
}

@Composable
fun PreviewScreen() {
    val nav = LocalTempo.current.nav
    Placeholder("Preview", "Piece 3.", "Start" to { nav.go(Screen.Workout) })
}

@Composable
fun WorkoutScreen() {
    val nav = LocalTempo.current.nav
    Placeholder("Workout", "Piece 3.", "Finish" to { nav.go(Screen.Summary) })
}

@Composable
fun SummaryScreen() {
    val nav = LocalTempo.current.nav
    Placeholder("Summary", "Piece 3.", "Done" to { nav.reset(Screen.Tabs) })
}
