package com.clupai.tempo.ui.screens.you

import androidx.compose.runtime.mutableIntStateOf
import com.clupai.tempo.data.Plan

/** Mirrors the prototype's `ui.editPlan` while building or editing a day plan. */
data class PlanPickState(
    var filter: String = "All",
    var query: String = "",
)

class EditPlanState(
    val day: Int,
    plan: Plan,
) {
    var plan: Plan = plan
    var dirty: Boolean = false
    var pick: PlanPickState = PlanPickState()
    var targetIndex: Int? = null
    val sheetEpoch = mutableIntStateOf(0)

    fun bumpSheet() {
        sheetEpoch.intValue++
    }
}

internal object PlanEditHolder {
    var current: EditPlanState? = null
}