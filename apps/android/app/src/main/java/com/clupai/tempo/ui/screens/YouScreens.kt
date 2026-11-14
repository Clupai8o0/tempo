package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.screens.you.AdjustedPlanScreen
import com.clupai.tempo.ui.screens.you.DayEditPlanScreen
import com.clupai.tempo.ui.screens.you.YouTabContent
import com.clupai.tempo.ui.screens.you.WeekPlanScreen

@Composable
fun YouTab() {
    YouTabContent()
}

@Composable
fun WeekScreen() {
    WeekPlanScreen()
}

@Composable
fun DayEditScreen(day: Int) {
    DayEditPlanScreen(day)
}

@Composable
fun AdjustedScreen() {
    AdjustedPlanScreen()
}