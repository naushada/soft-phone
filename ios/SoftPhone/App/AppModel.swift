import Foundation
import Combine
import Network

/// The settings being edited and the registration they drive.
@MainActor
final class AppModel: ObservableObject {
    let controller: RegistrationController
    let settings: SettingsModel
    let peers: PeerListModel
    let call: CallController
    private let monitor = NWPathMonitor()
    private let network = NetworkState()
    private var changes: NetworkChange?
    private var callWatch: AnyCancellable?

    init() {
        // a write to a client that has stopped must fail, not kill the app
        signal(SIGPIPE, SIG_IGN)

        let engine: SipEngine
        let store: SettingsStore
        let audio: CallAudio
        var peerModel = PeerListModel()
        let network = self.network
        #if DEBUG
        var demoScene: String?
        if let scene = DemoMode.scene {
            demoScene = scene
            engine = DemoMode.Engine(scene: scene)
            store = DemoMode.Store()
            audio = DemoMode.Audio()
            peerModel = PeerListModel { _ in DemoMode.Fetcher() }
        } else {
            (engine, store, audio) = AppModel.realParts(network)
        }
        #else
        (engine, store, audio) = AppModel.realParts(network)
        #endif

        let controller = RegistrationController(engine: engine)
        self.controller = controller
        peers = peerModel
        call = CallController(engine: engine, audio: audio)
        settings = SettingsModel(store: store, onApply: { controller.apply($0) })
        let changes = NetworkChange(isBusy: { [weak self] in self?.call.state.busy ?? false },
                                    restart: { [weak self] in
                                        guard let self else { return }
                                        self.controller.reapply(self.settings.settings)
                                    })
        self.changes = changes
        callWatch = call.$state.sink { [weak changes] _ in
            DispatchQueue.main.async { changes?.callStateChanged() }
        }
        monitor.pathUpdateHandler = { path in
            network.up = path.status == .satisfied
            // which network: the first interface the phone would use, for example "wifi:en0"
            let name = path.status == .satisfied
                ? path.availableInterfaces.first.map { "\($0.type):\($0.name)" } : nil
            DispatchQueue.main.async { changes.changed(to: name) }
        }
        monitor.start(queue: DispatchQueue(label: "softphone.network"))
        controller.apply(settings.settings)  // register at app start, if that is wanted

        #if DEBUG
        // Debug builds only: a login for the peer list from the launch environment, so a test
        // phone needs no typing (xcrun devicectl ... --environment-variables). Never logged.
        let env = ProcessInfo.processInfo.environment
        if let user = env["SOFTPHONE_SEED_PEER_USER"], let password = env["SOFTPHONE_SEED_PEER_PASSWORD"] {
            settings.edit(nil) {
                $0.peerListUser = user
                $0.peerListPassword = password
                if let url = env["SOFTPHONE_SEED_PEER_URL"] { $0.peerListUrl = url }
            }
            settings.save()
        }
        if let scene = demoScene, ["calling", "connected", "busy"].contains(scene) {
            let first = Peer(address: "sip:bob@demo.example:5080", user: "bob", name: "Bob")
            let call = self.call
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { call.call(first) }
        }
        #endif
    }

    private static func realParts(_ network: NetworkState) -> (SipEngine, SettingsStore, CallAudio) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let engine = LibraryEngine(directory: support.appendingPathComponent("SoftPhone"), networkUp: { network.up })
        return (engine, KeychainSettingsStore(), SystemCallAudio())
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
