import XCTest
@testable import SoftPhone

struct FakeAudio: CallAudio {
    var granted = true
    func begin() async -> Bool { granted }
    func end() {}
}

@MainActor
final class CallControllerTests: XCTestCase {
    private let bob = Peer(address: "sip:bob@h:5080", user: "bob", name: "Bob")

    private func make(granted: Bool = true) -> (FakeEngine, CallController) {
        let engine = FakeEngine()
        return (engine, CallController(engine: engine, audio: FakeAudio(granted: granted)))
    }

    private func settle() async { for _ in 0..<5 { await Task.yield() }; try? await Task.sleep(nanoseconds: 20_000_000) }

    private func deliver(_ engine: FakeEngine, _ event: CallEvent) async {
        engine.callListener?(event)
        await settle()
    }

    func testCallRingConnectHangUp() async {
        let (engine, c) = make()
        c.call(bob)
        XCTAssertEqual(c.state, .calling(bob))
        await settle()
        XCTAssertEqual(engine.calls, ["sip:bob@h:5080"])
        await deliver(engine, .ringing)
        XCTAssertEqual(c.state, .ringing(bob))
        await deliver(engine, .connected)
        guard case .connected(let p, _) = c.state else { return XCTFail("\(c.state)") }
        XCTAssertEqual(p, bob)
        c.disconnect()
        XCTAssertEqual(c.state, .ending(bob))
        XCTAssertEqual(engine.hangups, 1)
        await deliver(engine, .ended("hung up"))
        XCTAssertEqual(c.state, .idle)
    }

    func testOneCallAtATime() async {
        let (engine, c) = make()
        c.call(bob); c.call(bob)
        await settle()
        XCTAssertEqual(engine.calls.count, 1)
    }

    func testBusyStaysUntilDismissed() async {
        let (engine, c) = make()
        c.call(bob); await settle()
        await deliver(engine, .ended("486 Busy Here"))
        XCTAssertEqual(c.state, .failed(bob, "Busy"))
        XCTAssertFalse(c.state.busy)
        c.dismiss()
        XCTAssertEqual(c.state, .idle)
    }

    func testPeerHangingUpClosesThePanel() async {
        let (engine, c) = make()
        c.call(bob); await settle()
        await deliver(engine, .connected)
        await deliver(engine, .ended("peer hung up"))
        XCTAssertEqual(c.state, .idle)
    }

    func testNoMicrophoneNoCall() async {
        let (engine, c) = make(granted: false)
        c.call(bob); await settle()
        XCTAssertTrue(engine.calls.isEmpty)
        guard case .failed = c.state else { return XCTFail("\(c.state)") }
    }

    func testHangUpWhileAskingForTheMicrophoneSendsNothing() async {
        let (engine, c) = make()
        c.call(bob)
        c.disconnect()  // before the permission answer
        await settle()
        XCTAssertTrue(engine.calls.isEmpty)
        XCTAssertEqual(c.state, .idle)
    }

    func testClientRefusalShowsOnTheCall() async {
        let (engine, c) = make()
        c.call(bob); await settle()
        await deliver(engine, .error("already in a call"))
        XCTAssertEqual(c.state, .failed(bob, "already in a call"))
    }

    func testExplain() {
        XCTAssertEqual(CallController.explain("404 Not Found"), "Not found: this person is not registered")
        XCTAssertEqual(CallController.explain("480 Temporarily Unavailable"), "Not available")
        XCTAssertEqual(CallController.explain("not answered"), "No answer")
    }

    func testCallLine() {
        XCTAssertEqual(ControlProtocol.call("sip:bob@h:5080"), "CALL sip:bob@h:5080\n")
        XCTAssertNil(ControlProtocol.call("sip:bob@h\nQUIT"))
        XCTAssertNil(ControlProtocol.call("sip:bob @h"))
        XCTAssertNil(ControlProtocol.call("bob"))
        XCTAssertEqual(ControlProtocol.parse("RINGING"), .ringing)
        XCTAssertEqual(ControlProtocol.parse("CONNECTED"), .connected)
        XCTAssertEqual(ControlProtocol.parse("ENDED 486 Busy Here"), .ended("486 Busy Here"))
    }
}
