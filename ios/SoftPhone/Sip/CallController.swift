import Foundation

/// The call in progress, as the call panel shows it (SPEC.md section 5).
enum CallState: Equatable {
    case idle
    case calling(Peer)
    case ringing(Peer)
    /// Someone is calling us; it rings until we answer or decline.
    case incoming(Peer)
    /// We pressed Answer; waiting for the microphone and the client.
    case answering(Peer)
    case connected(Peer, since: Date)
    case ending(Peer)
    /// The call failed; stays until dismissed.
    case failed(Peer, String)

    var peer: Peer? {
        switch self {
        case .idle: return nil
        case .calling(let p), .ringing(let p), .incoming(let p), .answering(let p), .connected(let p, _), .ending(let p), .failed(let p, _): return p
        }
    }

    /// The incoming-call screen covers the app.
    var ringingIn: Bool {
        switch self {
        case .incoming, .answering: return true
        default: return false
        }
    }

    /// A call is under way: the list cannot start another (one call at a time).
    var busy: Bool {
        switch self {
        case .idle, .failed: return false
        default: return true
        }
    }
}

/// Microphone permission and the audio session around a call.
protocol CallAudio {
    func begin() async -> Bool
    func end()
    /// Whether this system can mute the microphone from the app (iOS 17 and later).
    var canMute: Bool { get }
    func setMuted(_ muted: Bool)
    /// Loudspeaker instead of the earpiece.
    func setSpeaker(_ on: Bool)
    /// The ringback tone, while the other phone rings.
    func setRingback(_ on: Bool)
}

@MainActor
final class CallController: ObservableObject {
    @Published private(set) var state = CallState.idle {
        didSet {
            if case .ringing = state { audio.setRingback(true) }
            else if case .ringing = oldValue { audio.setRingback(false) }
        }
    }
    @Published private(set) var muted = false
    @Published private(set) var speaker = false

    private let engine: SipEngine
    private let audio: CallAudio
    private let now: () -> Date

    /// Ends that need no explanation: the user or the peer hung up.
    private static let normalEnds: Set<String> = ["hung up", "cancelled", "peer hung up", "declined"]

    init(engine: SipEngine, audio: CallAudio, now: @escaping () -> Date = Date.init) {
        self.engine = engine
        self.audio = audio
        self.now = now
        engine.callListener = { [weak self] event in
            DispatchQueue.main.async { self?.onEvent(event) }
        }
    }

    func call(_ peer: Peer) {
        guard !state.busy else { return }
        state = .calling(peer)
        Task { [weak self] in
            guard let self else { return }
            let granted = await audio.begin()
            guard case .calling = state else { return audio.end() }  // hung up while asking
            guard granted else {
                audio.end()
                state = .failed(peer, "Microphone access is off: turn it on in Settings")
                return
            }
            engine.call(peer.address)
        }
    }

    /// Picks up the incoming call after the microphone is allowed.
    func answer() {
        guard case .incoming(let peer) = state else { return }
        state = .answering(peer)
        Task { [weak self] in
            guard let self else { return }
            let granted = await audio.begin()
            guard case .answering = state else { return audio.end() }  // the caller gave up meanwhile
            guard granted else {
                audio.end()
                engine.decline()
                state = .failed(peer, "Microphone access is off: turn it on in Settings")
                return
            }
            engine.answer()
        }
    }

    func decline() {
        guard case .incoming(let peer) = state else { return }
        state = .ending(peer)
        engine.decline()
    }

    /// Cancels a call that is ringing, or ends one that is up.
    func disconnect() {
        guard let peer = state.peer, state.busy else { return }
        if case .ending = state { return }
        if case .incoming = state { return decline() }
        let waitingForAudio = { if case .calling = state { return true } else { return false } }()
        state = .ending(peer)
        engine.hangup()
        if waitingForAudio { finish(.idle) }  // nothing was sent yet; the task above sees the change
    }

    var canMute: Bool { audio.canMute }

    func toggleMute() {
        guard case .connected = state else { return }
        muted.toggle()
        audio.setMuted(muted)
    }

    func toggleSpeaker() {
        guard case .connected = state else { return }
        speaker.toggle()
        audio.setSpeaker(speaker)
    }

    func dismiss() {
        if case .failed = state { state = .idle }
    }

    private func finish(_ next: CallState) {
        if muted { audio.setMuted(false) }
        muted = false
        speaker = false
        audio.end()
        state = next
    }

    private func onEvent(_ event: CallEvent) {
        if case .incoming(let uri, let name) = event {
            guard !state.busy else { return }
            let user = uri.dropFirst(4).prefix { $0 != "@" }
            state = .incoming(Peer(address: uri, user: String(user), name: name.isEmpty ? String(user) : name))
            return
        }
        guard let peer = state.peer, state.busy else { return }
        switch event {
        case .incoming: break
        case .ringing:
            if case .calling = state { state = .ringing(peer) }
        case .connected:
            switch state {
            case .calling, .ringing, .answering: state = .connected(peer, since: now())
            default: break
            }
        case .ended(let reason):
            if case .ending = state { return finish(.idle) }
            switch state {
            case .incoming, .answering:
                // we never picked up: tell the user about the missed call
                if reason == "caller cancelled" || reason == "not answered" { return finish(.failed(peer, "Missed call")) }
            default: break
            }
            finish(Self.normalEnds.contains(reason) ? .idle : .failed(peer, Self.explain(reason)))
        case .error(let text):
            finish(.failed(peer, text.isEmpty ? "The call failed" : text))
        }
    }

    /// "486 Busy Here" and the like, for people.
    static func explain(_ reason: String) -> String {
        switch reason.split(separator: " ").first.flatMap({ Int($0) }) {
        case 486?, 600?: return "Busy"
        case 480?: return "Not available"
        case 404?: return "Not found: this person is not registered"
        case 408?: return "No answer"
        case 603?: return "Declined"
        case let code?: return "The call failed (\(code))"
        case nil:
            switch reason {
            case "declined": return "Declined"
            case "not answered": return "No answer"
            case "no audio from peer": return "Ended: no audio from the other side"
            default: return reason.isEmpty ? "The call ended" : reason.prefix(1).uppercased() + reason.dropFirst()
            }
        }
    }
}
