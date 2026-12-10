import Foundation

/// The people to call: peers.txt without the user's own address, refreshed every 15 s while
/// the list is on screen. A failed fetch keeps the last list and says why.
@MainActor
final class PeerListModel: ObservableObject {
    @Published private(set) var peers: [Peer] = []
    /// Set when the last fetch failed; the list is then the older one.
    @Published private(set) var error: String?
    @Published private(set) var loaded = false

    static let interval: UInt64 = 15_000_000_000

    private let makeFetcher: (AccountSettings) -> PeerFetching?

    init(makeFetcher: @escaping (AccountSettings) -> PeerFetching? = PeerListModel.fetcher) {
        self.makeFetcher = makeFetcher
    }

    static func fetcher(_ s: AccountSettings) -> PeerFetching? {
        guard let url = URL(string: s.peerListUrl), url.scheme == "https" else { return nil }
        // the SIP login unless a login of its own is given for the list
        let own = !s.peerListUser.isEmpty
        return URLSessionPeerFetcher(url: url, user: own ? s.peerListUser : s.username,
                                     password: own ? s.peerListPassword : s.password)
    }

    func refresh(_ settings: AccountSettings) async {
        guard let fetcher = makeFetcher(settings) else { return }
        do {
            let text = try await fetcher.fetch()
            guard !Task.isCancelled else { return }
            let own = Set([settings.username, settings.effectiveAuthUsername])
            peers = Peer.parse(text).filter { !own.contains($0.user) }
            error = nil
            loaded = true
        } catch let failure as PeerError {
            if Task.isCancelled { return }
            // an account made by hand has no list login until one is typed in
            if failure == .badLogin && settings.peerListUser.isEmpty {
                error = "The server refused your login for the list. Is its address right? (Settings > Advanced)"
            } else {
                error = failure.text
            }
            loaded = true
        } catch {
            // cancelled
        }
    }

    /// Refreshes now and then every 15 s until the task is cancelled (the screen went away).
    func run(_ settings: @escaping () -> AccountSettings) async {
        while !Task.isCancelled {
            await refresh(settings())
            try? await Task.sleep(nanoseconds: Self.interval)
        }
    }
}
