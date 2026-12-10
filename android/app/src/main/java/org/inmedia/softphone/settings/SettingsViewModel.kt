package org.inmedia.softphone.settings

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel

/** Holds the settings being edited. Nothing here touches the network yet. */
class SettingsViewModel(
    private val store: SettingsStore,
    /** Told the account to use whenever the switch changes or the settings are saved. */
    private val onApply: (AccountSettings) -> Unit = {},
) : ViewModel() {
    // without "register at app start" the switch begins off
    var settings by mutableStateOf(store.load().let { if (it.registerAtStart) it else it.copy(registerEnabled = false) })
        private set

    /** Problems of every field; shown only for fields the user has touched. */
    var problems by mutableStateOf(Validator.validate(settings))
        private set

    var touched by mutableStateOf(emptySet<Field>())
        private set

    val canRegister get() = problems.isEmpty()

    fun edit(field: Field?, change: (AccountSettings) -> AccountSettings) {
        settings = change(settings).let {
            // an invalid account cannot stay switched on
            if (Validator.validate(it).isEmpty()) it else it.copy(registerEnabled = false)
        }
        problems = Validator.validate(settings)
        if (field != null) touched = touched + field
    }

    /** The switch only turns on when every field is valid; all errors then show. */
    fun setRegisterEnabled(on: Boolean) {
        if (on && !canRegister) {
            touched = Field.values().toSet()
            return
        }
        settings = settings.copy(registerEnabled = on)
        onApply(settings)
    }

    fun shownProblem(field: Field): String? = if (field in touched) problems[field] else null

    /** Called when the user leaves the screen. */
    fun save() {
        store.save(settings)
        onApply(settings)
    }
}
