import Foundation

/// The line protocol of `sip-client -a control` (stun repo, softphone/SPEC.md section 4).
enum ControlProtocol {
    enum Line: Equatable {
        /// No usable login is saved: send ACCOUNT.
        case needAccount
        case registered
        case registerFailed(code: Int)
        case error(String)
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
        default: return .other
        }
    }

    // A line ends in \n only.
    static func account(_ username: String, _ password: String) -> String { "ACCOUNT \(username) \(password)\n" }

    static let quit = "QUIT\n"
}
