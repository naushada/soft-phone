import Foundation

/// Turns the settings and the client's events into the `Registration` shown to the user.
/// The client retries a failed REGISTER itself (5 s, doubling to 5 min), so this only reports.
@MainActor
final class RegistrationController: ObservableObject {
    @Published private(set) var state = Registration.off

    private let engine: SipEngine
    private var wanted: AccountSettings?
    private var active: [String]?

    init(engine: SipEngine) {
        self.engine = engine
        // the engine calls from its own thread; the state changes on the main one
        engine.listener = { [weak self] event in
            DispatchQueue.main.async { self?.onEvent(event) }
        }
    }

    /// The settings to use now: registers, or unregisters when the switch is off.
    func apply(_ settings: AccountSettings) {
        if !settings.registerEnabled { return stop() }
        let key = Self.key(settings)
        if active == key { return }  // nothing that matters has changed
        wanted = settings
        active = key
        state = .registering
        engine.register(settings)
    }

    /// Registers again with the same settings, as when the phone changed network: the client
    /// is restarted, which also refreshes the DNS servers it uses.
    func reapply(_ settings: AccountSettings) {
        guard settings.registerEnabled, wanted != nil else { return }
        state = .registering
        engine.register(settings)
    }

    func stop() {
        let wasOn = wanted != nil
        wanted = nil
        active = nil
        if wasOn { engine.unregister() }
        state = .off
    }

    private func onEvent(_ event: EngineEvent) {
        guard let settings = wanted else { return }
        switch event.kind {
        case .ok: state = .registered(server: settings.server)
        case .failed: state = .failed(failureReason(code: event.code, networkUp: event.networkUp), code: event.code)
        case .error: state = .failed(.engine, code: 0)
        case .cleared: break
        }
    }

    /// Only these changes need a new REGISTER; the peer list and start-up options do not.
    private static func key(_ s: AccountSettings) -> [String] {
        [s.server, s.port, s.transport.rawValue, s.username, s.authUsername, s.password,
         s.effectiveDisplayName, s.expirySeconds]
    }
}
