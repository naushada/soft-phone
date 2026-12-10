import Foundation

/// Problems with the fields, by field. Empty means the account can register.
enum Validator {
    private static let host = "^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*$"
    private static let user = "^[a-z0-9._-]{1,64}$"
    private static let url = "^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[^\\s]*)?$"

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func validate(_ s: AccountSettings) -> [Field: String] {
        var problems: [Field: String] = [:]
        if s.server.count > 253 || !matches(s.server, host) {
            problems[.server] = "A host name, without http:// or a port"
        }
        if !matches(s.username, user) {
            problems[.username] = "Lower case letters, digits, . _ - (1 to 64)"
        }
        // the pipe protocol's rule for a password: 1 to 64 printable ASCII characters
        let printable = s.password.unicodeScalars.allSatisfy { (0x20...0x7E).contains($0.value) }
        if s.password.isEmpty || s.password.unicodeScalars.count > 64 || !printable {
            problems[.password] = "1 to 64 plain characters"
        }
        if s.displayName.count > 32 || s.displayName.unicodeScalars.contains(where: { $0.value < 0x20 || $0 == "\"" || $0 == "\\" }) {
            problems[.displayName] = "At most 32 characters, without \" or \\"
        }
        if let port = Int(s.port), (1...65535).contains(port) {} else { problems[.port] = "1 to 65535" }
        if !s.authUsername.isEmpty && !matches(s.authUsername, user) {
            problems[.authUsername] = "Lower case letters, digits, . _ - (1 to 64)"
        }
        if let expiry = Int(s.expirySeconds), (60...3600).contains(expiry) {} else { problems[.expiry] = "60 to 3600 seconds" }
        if !matches(s.peerListUrl, url) { problems[.peerListUrl] = "An https:// address" }
        return problems
    }
}
