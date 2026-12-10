package org.inmedia.softphone

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import org.inmedia.softphone.settings.SettingsStore
import org.inmedia.softphone.settings.SettingsViewModel
import org.inmedia.softphone.sip.RegistrationController
import org.inmedia.softphone.sip.SipEngine

/** The settings being edited and the registration they drive. */
class AppViewModel(store: SettingsStore, engine: SipEngine) : ViewModel() {
    val controller = RegistrationController(engine, viewModelScope)
    val settings = SettingsViewModel(store, onApply = controller::apply)

    init {
        controller.apply(settings.settings)  // register at app start, if that is wanted
    }

    override fun onCleared() = controller.stop()
}
