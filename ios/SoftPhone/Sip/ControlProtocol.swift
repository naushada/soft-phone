import Foundation

/// The line protocol of `sip-client -a control` (stun repo, softphone/SPEC.md section 4).
enum ControlProtocol {
    enum Line: Equatable {
        /// No usable login is saved: send ACCOUNT.
        case needAccount
        case registered
        case registerFailed(code: Int)
        case error(String)
        case ringing
        case incoming(uri: String, name: String)
        case connected
        case ended(String)
        /// Call events and anything else: not used by the registration screen.
        case other
    }

    /// What a line from the client means. Lines are never logged by this code: a `DEVICE`
    /// line carries passwords.
    static func parse(_ line: String) -> Line {
        let word = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let rest = line.contains(" ") ? String(line[line.index(after: line.firstIndex(of: " ")!)...]) : ""
        switch word {
        case "NEED_ACCOUNT": return .needAccount
        case "REGISTERED": return .registered
        case "REGISTER_FAILED": return .registerFailed(code: Int(rest.trimmingCharacters(in: .whitespaces)) ?? 0)
        case "ERROR": return .error(rest)
        case "RINGING": return .ringing
        case "INCOMING":
            let parts = rest.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard let uri = parts.first else { return .other }
            return .incoming(uri: String(uri), name: parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : "")
        case "CONNECTED": return .connected
        case "ENDED": return .ended(rest)
        default: return .other
        }
    }

    // A line ends in \n only.
    static func account(_ username: String, _ password: String) -> String { "ACCOUNT \(username) \(password)\n" }

    static let quit = "QUIT\n"
    static let hangup = "HANGUP\n"
    static let answer = "ANSWER\n"
    static let decline = "DECLINE\n"

    /// nil when the address could not be sent as one line (the client refuses spaces and control bytes).
    static func call(_ address: String) -> String? {
        guard address.hasPrefix("sip:"), address.utf8.count <= 400,
              !address.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value == 0x7F }) else { return nil }
        return "CALL \(address)\n"
    }
}
