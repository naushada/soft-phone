package org.inmedia.softphone.sip

/** What the status icon shows (SPEC.md section 4). */
sealed interface Registration {
    data object Off : Registration
    data object Registering : Registration
    data class Registered(val server: String) : Registration
    data class Failed(val reason: FailReason, val code: Int) : Registration
}

enum class FailReason { BAD_CREDENTIALS, UNREACHABLE, NO_NETWORK, SERVER_BUSY, ENGINE, OTHER }

fun Registration.label(): String = when (this) {
    Registration.Off -> "Not registered"
    Registration.Registering -> "Registering..."
    is Registration.Registered -> "Registered to $server"
    is Registration.Failed -> when (reason) {
        FailReason.BAD_CREDENTIALS -> "Wrong user or password"
        FailReason.UNREACHABLE -> "Server not reachable"
        FailReason.NO_NETWORK -> "No network"
        FailReason.SERVER_BUSY -> "Server busy"
        FailReason.ENGINE -> "The phone engine stopped"
        FailReason.OTHER -> "Failed (code $code)"
    }
}

/** The reason for a failed REGISTER: [code] is the SIP answer, 0 when there was none. */
fun failureReason(code: Int, networkUp: Boolean): FailReason = when {
    !networkUp -> FailReason.NO_NETWORK
    code == 401 || code == 403 -> FailReason.BAD_CREDENTIALS
    code == 0 || code == 408 -> FailReason.UNREACHABLE
    code in 500..599 -> FailReason.SERVER_BUSY
    else -> FailReason.OTHER
}
