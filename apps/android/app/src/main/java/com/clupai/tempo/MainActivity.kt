package com.clupai.tempo

import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.clupai.tempo.data.TempoStore
import com.clupai.tempo.ui.Nav
import com.clupai.tempo.ui.Screen
import com.clupai.tempo.ui.Sheets
import com.clupai.tempo.ui.Tempo
import com.clupai.tempo.ui.TempoApp
import com.clupai.tempo.ui.Toasts
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.runBlocking

/**
 * One [Tempo] per process. Rotation, theme and font-size changes recreate the activity; holding it here keeps
 * the screen stack, the open sheet and the store. Saves outlive the activity, so they use a process-wide scope.
 * After the process is killed the app reopens from the saved [com.clupai.tempo.data.AppState].
 */
private object TempoHolder {
    private var tempo: Tempo? = null

    fun get(context: Context): Tempo {
        tempo?.let { return it }
        val store = TempoStore(context.applicationContext, CoroutineScope(SupervisorJob() + Dispatchers.IO))
        // One small JSON read; the first frame needs to know which screen to open.
        val hasData = runBlocking { store.load() }
        return Tempo(store, Nav(if (hasData) Screen.Tabs else Screen.Welcome), Sheets(), Toasts()).also { tempo = it }
    }
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        val tempo = TempoHolder.get(this)
        setContent { TempoApp(tempo) }
    }
}
