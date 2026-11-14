package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.LocalTempo
import com.clupai.tempo.ui.NavKind
import com.clupai.tempo.ui.Screen

// Piece 2: welcome, onboarding, picker (who), PIN, add someone.

@Composable
fun WelcomeScreen() {
    val nav = LocalTempo.current.nav
    Placeholder(
        "Tempo",
        "Welcome. Piece 2 builds this.",
        "Get started" to { nav.go(Screen.Onboarding(0)) },
        "Who's training?" to { nav.go(Screen.Who) },
    )
}

@Composable
fun OnboardingScreen(step: Int) {
    val nav = LocalTempo.current.nav
    Placeholder(
        "Onboarding",
        "Step ${step + 1}. Piece 2 builds this.",
        "Next" to { nav.reset(Screen.Tabs, NavKind.Fade) },
    )
}

@Composable
fun WhoScreen() {
    val nav = LocalTempo.current.nav
    Placeholder("Who's training?", "Profile picker. Piece 2.", "Pick" to { nav.go(Screen.Pin("demo")) })
}

@Composable
fun PinScreen(profileId: String) {
    val nav = LocalTempo.current.nav
    Placeholder("PIN", "For $profileId. Piece 2.", "Unlock" to { nav.reset(Screen.Tabs) })
}
