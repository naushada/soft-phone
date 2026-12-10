import XCTest
import AVFoundation
@testable import SoftPhone

final class FakeAudio: CallAudio {
    var granted = true
    var canMute = true
    var mutedTo: [Bool] = []
    var speakerTo: [Bool] = []
    var ringbackTo: [Bool] = []
    init(granted: Bool = true) { self.granted = granted }
    func begin() async -> Bool { granted }
    func end() {}
    func setMuted(_ muted: Bool) { mutedTo.append(muted) }
    func setSpeaker(_ on: Bool) { speakerTo.append(on) }
    func setRingback(_ on: Bool) { ringbackTo.append(on) }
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

@MainActor
final class IncomingCallTests: XCTestCase {
    private func make(granted: Bool = true) -> (FakeEngine, CallController) {
        let engine = FakeEngine()
        return (engine, CallController(engine: engine, audio: FakeAudio(granted: granted)))
    }

    private func settle() async { for _ in 0..<5 { await Task.yield() }; try? await Task.sleep(nanoseconds: 20_000_000) }

    private func ring(_ engine: FakeEngine) async {
        engine.callListener?(.incoming(uri: "sip:bob@h:5080", name: "Bob"))
        await settle()
    }

    func testParse() {
        XCTAssertEqual(ControlProtocol.parse("INCOMING sip:bob@h:5080 Bob Smith"), .incoming(uri: "sip:bob@h:5080", name: "Bob Smith"))
        XCTAssertEqual(ControlProtocol.parse("INCOMING sip:bob@h:5080"), .incoming(uri: "sip:bob@h:5080", name: ""))
        XCTAssertEqual(ControlProtocol.parse("INCOMING"), .other)
    }

    func testAnswer() async {
        let (engine, c) = make()
        await ring(engine)
        guard case .incoming(let peer) = c.state else { return XCTFail("\(c.state)") }
        XCTAssertEqual(peer.name, "Bob"); XCTAssertEqual(peer.user, "bob")
        XCTAssertTrue(c.state.ringingIn)
        c.answer(); await settle()
        XCTAssertEqual(engine.answers, 1)
        engine.callListener?(.connected); await settle()
        guard case .connected = c.state else { return XCTFail("\(c.state)") }
        XCTAssertFalse(c.state.ringingIn)
        c.disconnect()
        engine.callListener?(.ended("hung up")); await settle()
        XCTAssertEqual(c.state, .idle)
    }

    func testDecline() async {
        let (engine, c) = make()
        await ring(engine)
        c.decline()
        XCTAssertEqual(engine.declines, 1)
        engine.callListener?(.ended("declined")); await settle()
        XCTAssertEqual(c.state, .idle)
    }

    func testCallerGivesUpIsAMissedCall() async {
        let (engine, c) = make()
        await ring(engine)
        engine.callListener?(.ended("caller cancelled")); await settle()
        XCTAssertEqual(c.state.peer?.user, "bob")
        guard case .failed(_, let why) = c.state else { return XCTFail("\(c.state)") }
        XCTAssertEqual(why, "Missed call")
        c.dismiss()
        XCTAssertEqual(c.state, .idle)
    }

    func testNoMicrophoneDeclines() async {
        let (engine, c) = make(granted: false)
        await ring(engine)
        c.answer(); await settle()
        XCTAssertEqual(engine.answers, 0)
        XCTAssertEqual(engine.declines, 1)
        guard case .failed = c.state else { return XCTFail("\(c.state)") }
    }

    func testAnIncomingCallDuringACallIsIgnored() async {
        let (engine, c) = make()
        c.call(Peer(address: "sip:carol@h", user: "carol", name: "Carol")); await settle()
        await ring(engine)
        XCTAssertEqual(c.state.peer?.user, "carol")
    }

    func testPressingDisconnectWhileRingingDeclines() async {
        let (engine, c) = make()
        await ring(engine)
        c.disconnect()
        XCTAssertEqual(engine.declines, 1)
    }
}

@MainActor
final class MuteAndSpeakerTests: XCTestCase {
    private let bob = Peer(address: "sip:bob@h:5080", user: "bob", name: "Bob")

    private func settle() async { for _ in 0..<5 { await Task.yield() }; try? await Task.sleep(nanoseconds: 20_000_000) }

    private func connected() async -> (FakeEngine, FakeAudio, CallController) {
        let engine = FakeEngine(), audio = FakeAudio()
        let c = CallController(engine: engine, audio: audio)
        c.call(bob); await settle()
        engine.callListener?(.connected); await settle()
        return (engine, audio, c)
    }

    func testToggles() async {
        let (_, audio, c) = await connected()
        c.toggleMute(); c.toggleSpeaker()
        XCTAssertTrue(c.muted); XCTAssertTrue(c.speaker)
        c.toggleMute()
        XCTAssertFalse(c.muted)
        XCTAssertEqual(audio.mutedTo, [true, false])
        XCTAssertEqual(audio.speakerTo, [true])
    }

    func testOnlyDuringAConnectedCall() async {
        let engine = FakeEngine(), audio = FakeAudio()
        let c = CallController(engine: engine, audio: audio)
        c.toggleMute(); c.toggleSpeaker()
        XCTAssertFalse(c.muted); XCTAssertFalse(c.speaker)
        XCTAssertTrue(audio.mutedTo.isEmpty)
    }

    func testTheNextCallStartsUnmutedOnTheEarpiece() async {
        let (engine, audio, c) = await connected()
        c.toggleMute(); c.toggleSpeaker()
        engine.callListener?(.ended("peer hung up")); await settle()
        XCTAssertFalse(c.muted); XCTAssertFalse(c.speaker)
        XCTAssertEqual(audio.mutedTo.last, false)  // the system microphone mute is released too
    }
}

@MainActor
final class RingbackTests: XCTestCase {
    private let bob = Peer(address: "sip:bob@h:5080", user: "bob", name: "Bob")

    private func settle() async { for _ in 0..<5 { await Task.yield() }; try? await Task.sleep(nanoseconds: 20_000_000) }

    func testToneIsPlayedWhileItRingsAndStopsAtTheAnswer() async {
        let engine = FakeEngine(), audio = FakeAudio()
        let c = CallController(engine: engine, audio: audio)
        c.call(bob); await settle()
        XCTAssertEqual(audio.ringbackTo, [])              // calling: nothing yet
        engine.callListener?(.ringing); await settle()
        XCTAssertEqual(audio.ringbackTo, [true])
        engine.callListener?(.connected); await settle()
        XCTAssertEqual(audio.ringbackTo, [true, false])
    }

    func testToneStopsWhenTheCallFailsOrIsCancelled() async {
        let engine = FakeEngine(), audio = FakeAudio()
        let c = CallController(engine: engine, audio: audio)
        c.call(bob); await settle()
        engine.callListener?(.ringing); await settle()
        engine.callListener?(.ended("486 Busy Here")); await settle()
        XCTAssertEqual(audio.ringbackTo, [true, false])
    }

    func testTheToneFile() {
        let wav = Ringback.wav()
        XCTAssertEqual(String(decoding: wav.prefix(4), as: UTF8.self), "RIFF")
        XCTAssertEqual(wav.count, 44 + 8000 * 5 * 2)      // 1 s on, 4 s off, 16-bit mono
        XCTAssertNotNil(try? AVAudioPlayer(data: wav))
        // the second part is silence, the first has sound
        let pcm = wav.dropFirst(44)
        XCTAssertTrue(pcm.prefix(16000).contains { $0 != 0 })
        XCTAssertTrue(pcm.dropFirst(16000).allSatisfy { $0 == 0 })
    }
}
