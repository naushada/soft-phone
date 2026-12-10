package org.inmedia.softphone.settings

/** Problems with the fields, by field. Empty means the account can register. */
object Validator {
    private val HOST = Regex("[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*")
    private val USER = Regex("[a-z0-9._-]{1,64}")
    private val URL = Regex("https://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[^\\s]*)?")

    fun validate(s: AccountSettings): Map<Field, String> {
        val problems = linkedMapOf<Field, String>()
        if (s.server.length > 253 || !HOST.matches(s.server)) {
            problems[Field.SERVER] = "A host name, without http:// or a port"
        }
        if (!USER.matches(s.username)) {
            problems[Field.USERNAME] = "Lower case letters, digits, . _ - (1 to 64)"
        }
        // the pipe protocol's rule for a password: 1 to 64 printable ASCII characters
        if (s.password.isEmpty() || s.password.length > 64 || s.password.any { it !in ' '..'~' }) {
            problems[Field.PASSWORD] = "1 to 64 plain characters"
        }
        if (s.displayName.length > 32 || s.displayName.any { it < ' ' || it == '"' || it == '\\' }) {
            problems[Field.DISPLAY_NAME] = "At most 32 characters, without \" or \\"
        }
        val port = s.port.toIntOrNull()
        if (port == null || port !in 1..65535) problems[Field.PORT] = "1 to 65535"
        if (s.authUsername.isNotEmpty() && !USER.matches(s.authUsername)) {
            problems[Field.AUTH_USERNAME] = "Lower case letters, digits, . _ - (1 to 64)"
        }
        val expiry = s.expirySeconds.toIntOrNull()
        if (expiry == null || expiry !in 60..3600) problems[Field.EXPIRY] = "60 to 3600 seconds"
        if (!URL.matches(s.peerListUrl)) problems[Field.PEER_LIST_URL] = "An https:// address"
        return problems
    }
}
