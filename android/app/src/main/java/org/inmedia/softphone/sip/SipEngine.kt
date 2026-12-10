package org.inmedia.softphone.sip

import org.inmedia.softphone.settings.AccountSettings

enum class EventKind { OK, FAILED, CLEARED, ERROR }

/**
 * One change reported by the SIP client. [code] is the SIP answer of a failure (0: none);
 * [text] is what an ERROR says.
 */
data class EngineEvent(
    val kind: EventKind,
    val code: Int = 0,
    val networkUp: Boolean = true,
    val text: String = "",
)

/** The SIP client, as the rest of the app sees it. */
interface SipEngine {
    /** Called from any thread. */
    var listener: ((EngineEvent) -> Unit)?

    /** Registers with these settings, replacing any earlier account. */
    fun register(settings: AccountSettings)

    /** Un-registers and stops; the engine then reports CLEARED. */
    fun unregister()
}
