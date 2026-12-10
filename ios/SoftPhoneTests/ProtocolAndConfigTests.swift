import XCTest
@testable import SoftPhone

final class ProtocolAndConfigTests: XCTestCase {
    func testParse() {
        XCTAssertEqual(ControlProtocol.parse("NEED_ACCOUNT"), .needAccount)
        XCTAssertEqual(ControlProtocol.parse("REGISTERED"), .registered)
        XCTAssertEqual(ControlProtocol.parse("REGISTER_FAILED 401"), .registerFailed(code: 401))
        XCTAssertEqual(ControlProtocol.parse("REGISTER_FAILED"), .registerFailed(code: 0))
        XCTAssertEqual(ControlProtocol.parse("ERROR bad thing"), .error("bad thing"))
        XCTAssertEqual(ControlProtocol.parse("INCOMING sip:bob@x"), .incoming(uri: "sip:bob@x", name: ""))
        XCTAssertEqual(ControlProtocol.parse("DEVICE secret secret Kitchen"), .other)
        XCTAssertEqual(ControlProtocol.parse(""), .other)
    }

    func testCommandsEndInNewlineOnly() {
        XCTAssertEqual(ControlProtocol.account("alice", "pw"), "ACCOUNT alice pw\n")
        XCTAssertEqual(ControlProtocol.quit, "QUIT\n")
    }

    func testFailureReasons() {
        XCTAssertEqual(failureReason(code: 401, networkUp: true), .badCredentials)
        XCTAssertEqual(failureReason(code: 403, networkUp: true), .badCredentials)
        XCTAssertEqual(failureReason(code: 0, networkUp: true), .unreachable)
        XCTAssertEqual(failureReason(code: 408, networkUp: true), .unreachable)
        XCTAssertEqual(failureReason(code: 503, networkUp: true), .serverBusy)
        XCTAssertEqual(failureReason(code: 404, networkUp: true), .other)
        XCTAssertEqual(failureReason(code: 401, networkUp: false), .noNetwork)
    }

    func testConfigHoldsNoPassword() {
        var s = AccountSettings()
        s.username = "alice"; s.password = "secret"; s.transport = .tcp; s.expirySeconds = "120"
        let lua = ClientConfig.lua(s, accountFile: "/x/account.lua")
        XCTAssertTrue(lua.contains("registrar = \"sip:in-media.duckdns.org:5080\""))
        XCTAssertTrue(lua.contains("account_file = \"/x/account.lua\""))
        XCTAssertTrue(lua.contains("display_name = \"alice\""))
        XCTAssertTrue(lua.contains("transport=tcp"))
        XCTAssertTrue(lua.contains("register_refresh_ms = 120000"))
        XCTAssertFalse(lua.contains("secret"))
        XCTAssertFalse(lua.contains("resolv_conf"))
        XCTAssertTrue(ClientConfig.lua(s, accountFile: "/x/a.lua", resolvConf: "/x/resolv.conf")
            .contains("resolv_conf = \"/x/resolv.conf\""))
    }
}
