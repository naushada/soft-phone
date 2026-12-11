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

    func testTheClientIsBoundToOneAddressWhenItIsKnown() {
        var a = AccountSettings(); a.transport = .udp
        let lua = ClientConfig.lua(a, accountFile: "/tmp/a", localAddress: "192.168.1.20")
        XCTAssertTrue(lua.contains("local_url = \"sip:192.168.1.20:5090;transport=udp\""))
    }

    func testTheWildcardIsOnlyTheFallbackAndTcpKeepsItsTransport() {
        var a = AccountSettings(); a.transport = .tcp
        let lua = ClientConfig.lua(a, accountFile: "/tmp/a")
        XCTAssertTrue(lua.contains("local_url = \"sip:0.0.0.0:5090;transport=tcp\""))
    }

    func testLocalAddressTowardTheLoopbackIsTheLoopback() {
        XCTAssertEqual(LocalAddress.toward(host: "127.0.0.1", port: "5080"), "127.0.0.1")
        XCTAssertNil(LocalAddress.toward(host: "no-such-host.invalid", port: "5080"))
    }
}
