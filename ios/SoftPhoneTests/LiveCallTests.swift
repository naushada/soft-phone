import XCTest
@testable import SoftPhone

/// Opt-in twice: it rings a real phone, so it runs only with `TEST_RUNNER_SOFTPHONE_LIVE_CALL=1`
/// in the environment of xcodebuild, and only with the ~/.sip files. Against the real server: reads ~/.sip/alice.env and ~/.sip/peers.env on the Mac at run
/// time (never printed, never stored), registers as alice, and calls the first peer that is online.
/// That phone rings for a moment. Skipped when the files are missing.
@MainActor
final class LiveCallTests: XCTestCase {
    private func env(_ name: String) throws -> [String: String] {
        let home = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"] ?? NSHomeDirectory()
        let file = URL(fileURLWithPath: home).appendingPathComponent(".sip/\(name)")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: file.path), "no ~/.sip/\(name)")
        var values: [String: String] = [:]
        for line in try String(contentsOf: file).split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { values[parts[0]] = parts[1] }
        }
        return values
    }

    private func wait(_ seconds: Double, until done: () -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end && !done() { try? await Task.sleep(nanoseconds: 100_000_000) }
    }

    func testCallsAnOnlinePeerAndHangsUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SOFTPHONE_LIVE_CALL"] == "1",
                          "rings a real phone: set TEST_RUNNER_SOFTPHONE_LIVE_CALL=1 to run it")
        signal(SIGPIPE, SIG_IGN)
        let alice = try env("alice.env"), peerEnv = try env("peers.env")
        let hostPort = try XCTUnwrap(alice["SIP_SERVER"]).split(separator: ":")
        var settings = AccountSettings()
        settings.server = String(hostPort[0])
        if hostPort.count > 1 { settings.port = String(hostPort[1]) }
        settings.username = "alice"
        settings.password = try XCTUnwrap(alice["SIP_PASSWORD"])
        settings.peerListUrl = try XCTUnwrap(peerEnv["SOFTPHONE_PEERS_URL"])
        settings.peerListUser = try XCTUnwrap(peerEnv["SOFTPHONE_PEERS_USER"])
        settings.peerListPassword = try XCTUnwrap(peerEnv["SOFTPHONE_PEERS_PASSWORD"])

        let engine = LibraryEngine(directory: FileManager.default.temporaryDirectory.appendingPathComponent("call-\(UUID().uuidString)"))
        let registration = RegistrationController(engine: engine)
        let call = CallController(engine: engine, audio: FakeAudio())
        settings.registerEnabled = true
        registration.apply(settings)
        await wait(30) { registration.state != .registering }
        XCTAssertEqual(registration.state, .registered(server: settings.server))

        let peers = PeerListModel()
        await peers.refresh(settings)
        let peer = try XCTUnwrap(peers.peers.first, "nobody else is online to call")

        call.call(peer)
        var seen: [String] = []
        func note() {
            let name: String
            switch call.state {
            case .calling: name = "calling"
            case .ringing: name = "ringing"
            case .connected: name = "connected"
            case .ending: name = "ending"
            case .incoming: name = "incoming"
            case .answering: name = "answering"
            case .failed(_, let why): name = "failed: \(why)"
            case .idle: name = "idle"
            }
            if seen.last != name { seen.append(name) }
        }
        // until it rings, is answered or fails
        await wait(30) {
            note()
            switch call.state { case .ringing, .connected, .failed: return true; default: return false }
        }
        note()
        let reached = seen
        call.disconnect()
        await wait(10) { note(); if case .ending = call.state { return false }; return true }
        note()
        print("LIVE CALL states: \(seen.joined(separator: " > "))")

        let rang = reached.contains("ringing") || reached.contains("connected")
        XCTAssertTrue(rang, "the call did not ring: \(reached)")
        XCTAssertEqual(call.state, .idle, "hang up left: \(seen)")

        registration.stop()
        await wait(5) { false }
    }
}
