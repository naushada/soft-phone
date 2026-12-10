import XCTest
@testable import SoftPhone

/// The real SIP client library, in this process, against a registrar that says 200 to every REGISTER.
final class LibraryEngineTests: XCTestCase {
    private var socketFd: Int32 = -1
    private var port: UInt16 = 0
    private var serving = true
    private var requests = 0

    override func setUp() {
        signal(SIGPIPE, SIG_IGN)
        socketFd = socket(AF_INET, SOCK_DGRAM, 0)
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        addr.sin_port = 0
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &addr) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) { _ = bind(socketFd, $0, len); getsockname(socketFd, $0, &len) }
        }
        port = UInt16(bigEndian: addr.sin_port)
        var timeout = timeval(tv_sec: 0, tv_usec: 200_000)
        setsockopt(socketFd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        Thread { [self] in serve() }.start()
    }

    override func tearDown() {
        serving = false
        usleep(300_000)
        close(socketFd)
    }

    private func serve() {
        var buffer = [UInt8](repeating: 0, count: 4096)
        while serving {
            var from = sockaddr_storage()
            var fromLen = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let n = withUnsafeMutablePointer(to: &from) { p in
                p.withMemoryRebound(to: sockaddr.self, capacity: 1) { recvfrom(socketFd, &buffer, buffer.count, 0, $0, &fromLen) }
            }
            if n <= 0 { continue }
            let text = String(decoding: buffer[0..<n], as: UTF8.self)
            guard text.hasPrefix("REGISTER ") else { continue }
            requests += 1
            // the client uses the short header names (v, f, t, i, m); a reply may use either
            func header(_ name: String, _ short: String) -> String {
                let line = text.components(separatedBy: "\r\n").first {
                    let l = $0.lowercased()
                    return l.hasPrefix(name.lowercased() + ":") || l.hasPrefix(short + ":")
                } ?? ""
                return name + ":" + line.drop(while: { $0 != ":" }).dropFirst()
            }
            let reply = "SIP/2.0 200 OK\r\n\(header("Via", "v"))\r\n\(header("From", "f"))\r\n\(header("To", "t"));tag=fake\r\n"
                + "\(header("Call-ID", "i"))\r\n\(header("CSeq", "cseq"))\r\n\(header("Contact", "m"));expires=300\r\nContent-Length: 0\r\n\r\n"
            _ = withUnsafePointer(to: &from) { p in
                p.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(socketFd, reply, reply.utf8.count, 0, $0, fromLen) }
            }
        }
    }

    func testRegistersThenStopsCleanly() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("engine-\(UUID().uuidString)")
        let engine = LibraryEngine(directory: dir)
        let registered = expectation(description: "registered")
        let cleared = expectation(description: "cleared")
        var settings = AccountSettings()
        settings.server = "127.0.0.1"; settings.port = String(port)
        settings.username = "alice"; settings.password = "pw"
        engine.listener = { event in
            if event.kind == .ok { registered.fulfill() }
            if event.kind == .cleared { cleared.fulfill() }
        }
        engine.register(settings)
        wait(for: [registered], timeout: 40)
        XCTAssertGreaterThan(requests, 0)
        engine.unregister()
        wait(for: [cleared], timeout: 10)
        // the password was never written to the config
        let config = try String(contentsOf: dir.appendingPathComponent("config.lua"))
        XCTAssertFalse(config.contains("pw"))
    }

    /// Needs `alice.env` (SIP_SERVER, SIP_PASSWORD) in the Mac's ~/.sip; skipped without it.
    /// Registers as alice on the real server and logs out again. Nothing is printed.
    func testRegistersWithTheRealServer() throws {
        let home = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"] ?? NSHomeDirectory()
        let file = URL(fileURLWithPath: home).appendingPathComponent(".sip/alice.env")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: file.path), "no ~/.sip/alice.env")
        let text = try String(contentsOf: file)
        var values: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { values[parts[0]] = parts[1] }
        }
        let server = try XCTUnwrap(values["SIP_SERVER"]).split(separator: ":")
        var settings = AccountSettings()
        settings.server = String(server[0])
        if server.count > 1 { settings.port = String(server[1]) }
        settings.username = "alice"
        settings.password = try XCTUnwrap(values["SIP_PASSWORD"])
        XCTAssertTrue(Validator.validate(settings).isEmpty)

        let engine = LibraryEngine(directory: FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString)"))
        let registered = expectation(description: "registered")
        let cleared = expectation(description: "cleared")
        var failure: EngineEvent?
        engine.listener = { event in
            switch event.kind {
            case .ok: registered.fulfill()
            case .cleared: cleared.fulfill()
            default: failure = event
            }
        }
        engine.register(settings)
        wait(for: [registered], timeout: 60)
        XCTAssertNil(failure, "failed with code \(failure?.code ?? 0)")
        engine.unregister()
        wait(for: [cleared], timeout: 10)
    }
}
