package com.clupai.tempo.data

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import com.clupai.tempo.domain.prepareState
import java.time.LocalDate

private val Context.dataStore by preferencesDataStore(name = "tempo")
private val KEY = stringPreferencesKey("state")

/**
 * The one place state lives. Screens read [state] and change it only through [update], which saves in the
 * background. The prototype saved to localStorage after every change; this does the same.
 * A later backend sync sits behind this class, so screens never change when it arrives.
 */
class TempoStore(private val context: Context, private val scope: CoroutineScope) {
    private val _state = MutableStateFlow(AppState())
    val state: StateFlow<AppState> = _state.asStateFlow()

    /** Reads the saved state once at start. Returns false when there was nothing saved (first run). */
    suspend fun load(today: LocalDate = LocalDate.now()): Boolean {
        val raw = context.dataStore.data.first()[KEY] ?: return false
        _state.value = runCatching { prepareState(decodeState(raw), today) }.getOrElse { freshState() }
        return true
    }

    fun update(change: (AppState) -> AppState) {
        val next = change(_state.value)
        _state.value = next
        scope.launch {
            context.dataStore.edit { it[KEY] = encodeState(next) }
        }
    }

    /** "Reset everything" in You. */
    fun reset() {
        _state.value = AppState()
        scope.launch { context.dataStore.edit { it.remove(KEY) } }
    }
}
