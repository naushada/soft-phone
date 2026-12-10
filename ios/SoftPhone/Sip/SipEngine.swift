import Foundation

enum EventKind { case ok, failed, cleared, error }

/// One change reported by the SIP client. `code` is the SIP answer of a failure (0: none);
/// `text` is what an ERROR says.
struct EngineEvent: Equatable {
    var kind: EventKind
    var code = 0
    var networkUp = true
    var text = ""
}

/// The SIP client, as the rest of the app sees it.
protocol SipEngine: AnyObject {
    /// Called from any thread.
    var listener: ((EngineEvent) -> Void)? { get set }
    /// Registers with these settings, replacing any earlier account.
    func register(_ settings: AccountSettings)
    /// Un-registers and stops; the engine then reports `.cleared`.
    func unregister()
}
