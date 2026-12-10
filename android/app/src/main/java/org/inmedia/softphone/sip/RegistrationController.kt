package org.inmedia.softphone.sip

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import org.inmedia.softphone.settings.AccountSettings

/**
 * Turns the settings and the client's events into the [Registration] shown to the user.
 * The client retries a failed REGISTER itself (5 s, doubling to 5 min), so this only reports.
 */
class RegistrationController(
    private val engine: SipEngine,
    private val scope: CoroutineScope,
) {
    private val _state = MutableStateFlow<Registration>(Registration.Off)
    val state: StateFlow<Registration> = _state.asStateFlow()

    private var wanted: AccountSettings? = null
    private var active: List<Any>? = null

    init {
        // the engine calls from its own thread; the state changes on the scope's
        engine.listener = { event -> scope.launch { onEvent(event) } }
    }

    /** The settings to use now: registers, or unregisters when the switch is off. */
    fun apply(settings: AccountSettings) {
        if (!settings.registerEnabled) return stop()
        val key = keyOf(settings)
        if (active == key) return  // nothing that matters has changed
        wanted = settings
        active = key
        _state.value = Registration.Registering
        engine.register(settings)
    }

    fun stop() {
        val wasOn = wanted != null
        wanted = null
        active = null
        if (wasOn) engine.unregister()
        _state.value = Registration.Off
    }

    private fun onEvent(event: EngineEvent) {
        val settings = wanted ?: return
        _state.value = when (event.kind) {
            EventKind.OK -> Registration.Registered(settings.server)
            EventKind.FAILED -> Registration.Failed(failureReason(event.code, event.networkUp), event.code)
            EventKind.ERROR -> Registration.Failed(FailReason.ENGINE, 0)
            EventKind.CLEARED -> return
        }
    }

    /** Only these changes need a new REGISTER; the peer list and start-up options do not. */
    private fun keyOf(s: AccountSettings): List<Any> = listOf(
        s.server, s.port, s.transport, s.username, s.authUsername, s.password,
        s.effectiveDisplayName, s.expirySeconds,
    )
}
