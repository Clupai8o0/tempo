package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.screens.workout.HomeTabContent
import com.clupai.tempo.ui.screens.workout.PreviewScreenContent
import com.clupai.tempo.ui.screens.workout.SummaryScreenContent
import com.clupai.tempo.ui.screens.workout.WorkoutScreenContent

@Composable
fun HomeTab() {
    HomeTabContent()
}

@Composable
fun PreviewScreen() {
    PreviewScreenContent()
}

@Composable
fun WorkoutScreen() {
    WorkoutScreenContent()
}

@Composable
fun SummaryScreen() {
    SummaryScreenContent()
}