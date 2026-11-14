package com.clupai.tempo.ui.screens.onboarding

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.clupai.tempo.domain.OnboardDraft

/** Transient onboarding state, mirroring the prototype's `draft` and PIN buffer globals. */
object OnboardSession {
    var draft: OnboardDraft? by mutableStateOf(null)
    var backAnim: Boolean by mutableStateOf(false)
    var pinBuf: String by mutableStateOf("")

    fun clearDraft() {
        draft = null
        backAnim = false
    }

    fun clearPin() {
        pinBuf = ""
    }
}