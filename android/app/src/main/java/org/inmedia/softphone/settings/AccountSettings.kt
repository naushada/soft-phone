package org.inmedia.softphone.settings

enum class Transport { UDP, TCP }

/** What the user types on the settings screen (SPEC.md section 3b). */
data class AccountSettings(
    val server: String = DEFAULT_SERVER,
    val username: String = "",
    val password: String = "",
    val displayName: String = "",
    val port: String = "5080",
    val transport: Transport = Transport.UDP,
    val authUsername: String = "",
    val expirySeconds: String = "300",
    val peerListUrl: String = "https://$DEFAULT_SERVER/peers.txt",
    val peerListUser: String = "",
    val peerListPassword: String = "",
    val registerAtStart: Boolean = true,
    val registerEnabled: Boolean = false,
) {
    /** The name other users see: the username when none is given. */
    val effectiveDisplayName get() = displayName.ifBlank { username }

    /** The digest user: the username unless a different one is given. */
    val effectiveAuthUsername get() = authUsername.ifBlank { username }

    companion object {
        const val DEFAULT_SERVER = "in-media.duckdns.org"
    }
}

enum class Field { SERVER, USERNAME, PASSWORD, DISPLAY_NAME, PORT, AUTH_USERNAME, EXPIRY, PEER_LIST_URL }
