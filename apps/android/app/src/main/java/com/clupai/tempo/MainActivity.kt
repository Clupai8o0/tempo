package com.clupai.tempo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.remember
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

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        // Saves outlive the activity, so they run on a process-wide scope, not lifecycleScope.
        val store = TempoStore(applicationContext, CoroutineScope(SupervisorJob() + Dispatchers.IO))
        // One small JSON read; the first frame needs to know which screen to open.
        val hasData = runBlocking { store.load() }
        setContent {
            val tempo = remember {
                Tempo(store, Nav(if (hasData) Screen.Tabs else Screen.Welcome), Sheets(), Toasts())
            }
            TempoApp(tempo)
        }
    }
}
