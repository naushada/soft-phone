import Foundation

/// Decides when the SIP client must be restarted because the phone changed network (Wi-Fi to
/// mobile data and back): the DNS servers it was started with, and its address, are then wrong,
/// and every request fails with "server busy" until the app is restarted. A call in progress is
/// never cut: the restart waits until it ends.
@MainActor
final class NetworkChange {
    private var signature: String?
    private var pending = false
    private let isBusy: () -> Bool
    private let restart: () -> Void

    init(isBusy: @escaping () -> Bool, restart: @escaping () -> Void) {
        self.isBusy = isBusy
        self.restart = restart
    }

    /// The network as it is now, for example "wifi:en0"; nil when there is none.
    func changed(to now: String?) {
        defer { signature = now ?? signature }
        guard let now, let before = signature, now != before else { return }
        pending = true
        restartIfPossible()
    }

    /// A call ended or the call state changed: do a restart that was waiting.
    func callStateChanged() { restartIfPossible() }

    private func restartIfPossible() {
        guard pending, !isBusy() else { return }
        pending = false
        restart()
    }
}
