package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.Screen

// Piece 4: library tab, progress tab, one-lift page.

@Composable
fun LibraryTab() {
    Placeholder("Library", "Piece 4.")
}

@Composable
fun ProgressTab() {
    val nav = LocalTempo.current.nav
    Placeholder("Progress", "Piece 4.", "Squat" to { nav.go(Screen.Lift("squat")) })
}

@Composable
fun LiftScreen(exerciseId: String) {
    Placeholder("Lift", "$exerciseId. Piece 4.")
}
