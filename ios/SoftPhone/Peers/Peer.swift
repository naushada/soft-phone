import Foundation

/// One line of peers.txt: `sip:bob@in-media.duckdns.org:5080 bob` (stun repo, server/peerlist).
struct Peer: Equatable, Identifiable {
    let address: String   // the SIP address to call
    let user: String      // the part before @
    let name: String      // what the list shows; the user name when none is given
    var id: String { address }

    /// Lines that are not a SIP address are ignored. The same address is listed once.
    static func parse(_ text: String) -> [Peer] {
        var seen = Set<String>()
        var peers: [Peer] = []
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard let first = parts.first, first.hasPrefix("sip:"), let at = first.firstIndex(of: "@") else { continue }
            let user = String(first[first.index(first.startIndex, offsetBy: 4)..<at])
            let address = String(first)
            guard !user.isEmpty, seen.insert(address).inserted else { continue }
            let name = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
            peers.append(Peer(address: address, user: user, name: name.isEmpty ? user : name))
        }
        return peers
    }
}
