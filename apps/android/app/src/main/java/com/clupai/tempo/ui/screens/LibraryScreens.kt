package com.clupai.tempo.ui.screens

import androidx.compose.runtime.Composable
import com.clupai.tempo.ui.screens.library.LiftScreenBody
import com.clupai.tempo.ui.screens.library.LibraryTabBody
import com.clupai.tempo.ui.screens.library.MilestoneDetailSheetContent
import com.clupai.tempo.ui.screens.library.MilestonesSheetContent
import com.clupai.tempo.ui.screens.library.ProgressTabBody
import com.clupai.tempo.ui.screens.library.ReceiptSheetContent

/** Piece 4: library tab, progress tab, one-lift page, fix a set, add your own move, milestones, receipt. */

@Composable
fun LibraryTab() {
    LibraryTabBody()
}

@Composable
fun ProgressTab() {
    ProgressTabBody()
}

@Composable
fun LiftScreen(exerciseId: String) {
    LiftScreenBody(exerciseId)
}

/** Opens the all-milestones sheet (prototype `milestonesSheet`). Piece 5 You tab can call this. */
@Composable
fun MilestonesSheet() {
    MilestonesSheetContent()
}

/** Opens one milestone detail sheet (prototype `milestoneSheet`). */
@Composable
fun MilestoneSheet(milestoneId: String) {
    MilestoneDetailSheetContent(milestoneId)
}

/** Opens the Sunday receipt sheet (prototype `receiptSheet`). */
@Composable
fun ReceiptSheet() {
    ReceiptSheetContent()
}