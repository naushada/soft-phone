package org.inmedia.softphone

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.compose.viewModel
import org.inmedia.softphone.settings.PreferencesStore
import org.inmedia.softphone.settings.SettingsScreen
import org.inmedia.softphone.settings.SettingsViewModel

class MainActivity : ComponentActivity() {
    private lateinit var settings: SettingsViewModel

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = PreferencesStore(applicationContext)
        setContent {
            settings = viewModel(factory = object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T = SettingsViewModel(store) as T
            })
            MaterialTheme {
                Surface(Modifier.fillMaxSize()) {
                    SettingsScreen(settings, Modifier.safeDrawingPadding())
                }
            }
        }
    }

    /** Settings are saved when the user leaves the screen. */
    override fun onStop() {
        super.onStop()
        if (::settings.isInitialized) settings.save()
    }
}
