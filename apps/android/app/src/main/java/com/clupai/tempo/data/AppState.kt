package com.clupai.tempo.data

import kotlinx.serialization.Serializable

/**
 * Everything the app keeps, in one value, the same shape as the prototype's `tempo-revamp-v2` JSON.
 * Piece 1 fills this in from `freshState()` and the profile objects in index.html.
 */
@Serializable
data class AppState(
    val calm: Boolean = false,
    val owner: String? = null,
    val current: String? = null,
)

/** The theme id for the person using the app now. Piece 1: read it from the current profile. */
fun AppState.themeId(): String = "sunset"
