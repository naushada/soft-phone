package org.inmedia.softphone.sip

/** The line protocol of `sip-client -a control` (stun repo, softphone/SPEC.md section 4). */
object ControlProtocol {
    sealed interface Line {
        /** No usable login is saved: send ACCOUNT. */
        data object NeedAccount : Line
        data object Registered : Line
        data class RegisterFailed(val code: Int) : Line
        data class Error(val text: String) : Line
        /** Call events and anything else: not used by the registration screen. */
        data object Other : Line
    }

    /**
     * What a line from the client means. Lines are never logged by this code: a `DEVICE`
     * line carries passwords.
     */
    fun parse(line: String): Line {
        val word = line.substringBefore(' ')
        val rest = if (' ' in line) line.substringAfter(' ') else ""
        return when (word) {
            "NEED_ACCOUNT" -> Line.NeedAccount
            "REGISTERED" -> Line.Registered
            "REGISTER_FAILED" -> Line.RegisterFailed(rest.trim().toIntOrNull() ?: 0)
            "ERROR" -> Line.Error(rest)
            else -> Line.Other
        }
    }

    // A line ends in \n only, whatever the platform's separator is.
    fun account(username: String, password: String) = "ACCOUNT $username $password\n"

    const val QUIT = "QUIT\n"
}
