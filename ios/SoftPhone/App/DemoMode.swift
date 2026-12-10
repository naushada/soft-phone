#if DEBUG
import Foundation

/// `-demo <scene>` on the launch arguments: the app with a pretend server and made-up people,
/// to look at a screen (and take screenshots for the docs) without a network or an account.
/// Scenes: main, settings, calling, connected, busy, incoming, missed. Compiled out of release builds.
enum DemoMode {
    static var scene: String? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-demo") else { return nil }
        return i + 1 < args.count ? args[i + 1] : "main"
    }

    static let peers = """
    sip:bob@demo.example:5080 Bob
    sip:carol@demo.example:5080 Carol Jones
    sip:kitchen@demo.example:5080 Kitchen phone
    """

    final class Store: SettingsStore {
        func load() -> AccountSettings {
            var s = AccountSettings()
            s.server = "demo.example"; s.username = "alice"; s.password = "demo"; s.registerEnabled = true
            return s
        }
        func save(_ settings: AccountSettings) {}
    }

    struct Audio: CallAudio {
        func begin() async -> Bool { true }
        func end() {}
        var canMute: Bool { true }
        func setMuted(_ muted: Bool) {}
        func setSpeaker(_ on: Bool) {}
        func setRingback(_ on: Bool) {}
    }

    struct Fetcher: PeerFetching {
        func fetch() async throws -> String { DemoMode.peers }
    }

    /// Answers like a server that is always up, and plays the scene's call.
    final class Engine: SipEngine {
        var listener: ((EngineEvent) -> Void)?
        var callListener: ((CallEvent) -> Void)?
        private let scene: String

        init(scene: String) { self.scene = scene }

        private func later(_ seconds: Double, _ work: @escaping () -> Void) {
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: work)
        }

        func register(_ settings: AccountSettings) {
            later(0.3) { self.listener?(EngineEvent(kind: .ok)) }
            if scene == "incoming" { later(1.5) { self.callListener?(.incoming(uri: "sip:carol@demo.example:5080", name: "Carol Jones")) } }
            if scene == "missed" {
                later(1.5) { self.callListener?(.incoming(uri: "sip:carol@demo.example:5080", name: "Carol Jones")) }
                later(2.5) { self.callListener?(.ended("caller cancelled")) }
            }
        }

        func unregister() { listener?(EngineEvent(kind: .cleared)) }

        func call(_ address: String) {
            later(0.2) { self.callListener?(.ringing) }
            switch scene {
            case "connected": later(0.6) { self.callListener?(.connected) }
            case "busy": later(0.6) { self.callListener?(.ended("486 Busy Here")) }
            default: break
            }
        }

        func hangup() { later(0.1) { self.callListener?(.ended("hung up")) } }
        func answer() { later(0.1) { self.callListener?(.connected) } }
        func decline() { later(0.1) { self.callListener?(.ended("declined")) } }
    }
}
#endif
