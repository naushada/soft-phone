import Foundation

enum Transport: String, Codable, CaseIterable { case udp = "UDP", tcp = "TCP" }

/// What the user types on the settings screen (SPEC.md section 3b).
struct AccountSettings: Equatable, Codable {
    static let defaultServer = "in-media.duckdns.org"

    var server = defaultServer
    var username = ""
    var password = ""
    var displayName = ""
    var port = "5080"
    var transport = Transport.udp
    var authUsername = ""
    var expirySeconds = "300"
    // /device/peers.txt takes a SIP login, so no second password: the peer list user and
    // password below are only for a list with a login of its own
    var peerListUrl = "https://\(defaultServer)/device/peers.txt"
    var peerListUser = ""
    var peerListPassword = ""
    var registerAtStart = true
    var registerEnabled = false

    /// The two passwords live in the Keychain, never in the stored settings.
    enum CodingKeys: String, CodingKey {
        case server, username, displayName, port, transport, authUsername, expirySeconds
        case peerListUrl, peerListUser, registerAtStart, registerEnabled
    }

    /// The name other users see: the username when none is given.
    var effectiveDisplayName: String { displayName.isEmpty ? username : displayName }
    /// The digest user: the username unless a different one is given.
    var effectiveAuthUsername: String { authUsername.isEmpty ? username : authUsername }
}

enum Field: CaseIterable {
    case server, username, password, displayName, port, authUsername, expiry, peerListUrl
}
