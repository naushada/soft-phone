package org.inmedia.softphone

import android.content.Context
import android.net.ConnectivityManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.compose.viewModel
import java.io.File
import org.inmedia.softphone.settings.PreferencesStore
import org.inmedia.softphone.settings.SettingsScreen
import org.inmedia.softphone.sip.AndroidClientLauncher
import org.inmedia.softphone.sip.PipeEngine
import org.inmedia.softphone.ui.MainScreen

class MainActivity : ComponentActivity() {
    private var app: AppViewModel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val context = applicationContext
        setContent {
            val vm: AppViewModel = viewModel(factory = object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T =
                    AppViewModel(PreferencesStore(context), pipeEngine(context)) as T
            })
            app = vm
            val state by vm.controller.state.collectAsState()
            var inSettings by rememberSaveable { mutableStateOf(false) }
            BackHandler(inSettings) {
                vm.settings.save()  // leaving the screen applies the account
                inSettings = false
            }
            MaterialTheme {
                Surface(Modifier.fillMaxSize()) {
                    if (inSettings) {
                        SettingsScreen(vm.settings, Modifier.safeDrawingPadding())
                    } else {
                        MainScreen(state, { inSettings = true }, Modifier.safeDrawingPadding())
                    }
                }
            }
        }
    }

    /** Settings are saved (and applied) when the user leaves the app. */
    override fun onStop() {
        super.onStop()
        app?.settings?.save()
    }
}

private fun pipeEngine(context: Context): PipeEngine {
    val saved = File(context.noBackupFilesDir, "account.lua")
    val connectivity = context.getSystemService(ConnectivityManager::class.java)
    return PipeEngine(
        launcher = AndroidClientLauncher(context),
        networkUp = { connectivity.activeNetwork != null },
        accountFile = saved.path,
        forgetSavedLogin = { saved.delete() },
    )
}
