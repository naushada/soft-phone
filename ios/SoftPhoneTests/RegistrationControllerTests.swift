import XCTest
@testable import SoftPhone

final class FakeEngine: SipEngine {
    var listener: ((EngineEvent) -> Void)?
    var callListener: ((CallEvent) -> Void)?
    var calls: [String] = []
    var hangups = 0
    var answers = 0
    var declines = 0
    func answer() { answers += 1 }
    func decline() { declines += 1 }
    func call(_ address: String) { calls.append(address) }
    func hangup() { hangups += 1 }
    var registered: [AccountSettings] = []
    var unregisters = 0
    func register(_ settings: AccountSettings) { registered.append(settings) }
    func unregister() { unregisters += 1 }
}

@MainActor
final class RegistrationControllerTests: XCTestCase {
    private func settings(on: Bool = true) -> AccountSettings {
        var s = AccountSettings()
        s.username = "alice"; s.password = "pw"; s.registerEnabled = on
        return s
    }

    private func deliver(_ engine: FakeEngine, _ event: EngineEvent) async {
        engine.listener?(event)
        await Task.yield(); await Task.yield()
        try? await Task.sleep(nanoseconds: 20_000_000)
    }

    func testRegistersAndReports() async {
        let engine = FakeEngine(), c = RegistrationController(engine: engine)
        c.apply(settings())
        XCTAssertEqual(c.state, .registering)
        await deliver(engine, EngineEvent(kind: .ok))
        XCTAssertEqual(c.state, .registered(server: "in-media.duckdns.org"))
        await deliver(engine, EngineEvent(kind: .failed, code: 401))
        XCTAssertEqual(c.state, .failed(.badCredentials, code: 401))
    }

    func testSameSettingsDoNotRegisterAgain() {
        let engine = FakeEngine(), c = RegistrationController(engine: engine)
        c.apply(settings()); c.apply(settings())
        XCTAssertEqual(engine.registered.count, 1)
        var s = settings(); s.peerListUser = "x"  // not part of the registration
        c.apply(s)
        XCTAssertEqual(engine.registered.count, 1)
        s.port = "5060"
        c.apply(s)
        XCTAssertEqual(engine.registered.count, 2)
    }

    func testSwitchOffUnregisters() {
        let engine = FakeEngine(), c = RegistrationController(engine: engine)
        c.apply(settings())
        c.apply(settings(on: false))
        XCTAssertEqual(engine.unregisters, 1)
        XCTAssertEqual(c.state, .off)
    }

    func testEventsAfterStopAreIgnored() async {
        let engine = FakeEngine(), c = RegistrationController(engine: engine)
        c.apply(settings()); c.stop()
        await deliver(engine, EngineEvent(kind: .ok))
        XCTAssertEqual(c.state, .off)
    }
}
