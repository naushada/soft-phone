import Foundation
import Network

/// The settings being edited and the registration they drive.
@MainActor
final class AppModel: ObservableObject {
    let controller: RegistrationController
    let settings: SettingsModel
    let peers = PeerListModel()
    let call: CallController
    private let monitor = NWPathMonitor()
    private let network = NetworkState()

    init() {
        // a write to a client that has stopped must fail, not kill the app
        signal(SIGPIPE, SIG_IGN)
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let network = self.network
        let engine = LibraryEngine(directory: support.appendingPathComponent("SoftPhone"), networkUp: { network.up })
        let controller = RegistrationController(engine: engine)
        self.controller = controller
        call = CallController(engine: engine, audio: SystemCallAudio())
        settings = SettingsModel(store: KeychainSettingsStore(), onApply: { controller.apply($0) })
        monitor.pathUpdateHandler = { path in network.up = path.status == .satisfied }
        monitor.start(queue: DispatchQueue(label: "softphone.network"))
        controller.apply(settings.settings)  // register at app start, if that is wanted
    }
}

/// Whether the phone has a network, read from the client's thread.
final class NetworkState: @unchecked Sendable {
    private let lock = NSLock()
    private var value = true
    var up: Bool {
        get { lock.lock(); defer { lock.unlock() }; return value }
        set { lock.lock(); value = newValue; lock.unlock() }
    }
}
