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

/// What happens to the call in progress.
enum CallEvent: Equatable {
    case ringing
    /// Someone is calling; it rings until `answer()` or `decline()`.
    case incoming(uri: String, name: String)
    case connected
    /// The call is over; the text says why ("486 Busy Here", "hung up", "peer hung up", ...).
    case ended(String)
    /// The client refused a call command ("already in a call").
    case error(String)
}

/// The SIP client, as the rest of the app sees it.
protocol SipEngine: AnyObject {
    /// Called from any thread.
    var listener: ((EngineEvent) -> Void)? { get set }
    /// Call events; called from any thread.
    var callListener: ((CallEvent) -> Void)? { get set }
    /// Registers with these settings, replacing any earlier account.
    func register(_ settings: AccountSettings)
    /// Un-registers and stops; the engine then reports `.cleared`.
    func unregister()
    /// Calls this SIP address.
    func call(_ address: String)
    /// Ends or cancels the call in progress.
    func hangup()
    /// Answers the incoming call that is ringing.
    func answer()
    /// Refuses the incoming call that is ringing.
    func decline()
}
