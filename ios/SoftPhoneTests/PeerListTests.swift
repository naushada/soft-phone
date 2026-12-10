import XCTest
@testable import SoftPhone

struct FakeFetcher: PeerFetching {
    var result: Result<String, PeerError>
    func fetch() async throws -> String { try result.get() }
}

final class PeerParseTests: XCTestCase {
    func testParse() {
        let text = """
        sip:bob@in-media.duckdns.org:5080 bob
        sip:00000000cbc8edf5@in-media.duckdns.org:5080 Pi desk phone
        sip:carol@in-media.duckdns.org:5080
        sip:bob@in-media.duckdns.org:5080 again
        not a peer
        sip:@x nobody

        """
        let peers = Peer.parse(text)
        XCTAssertEqual(peers.map(\.user), ["bob", "00000000cbc8edf5", "carol"])
        XCTAssertEqual(peers.map(\.name), ["bob", "Pi desk phone", "carol"])
        XCTAssertEqual(peers[0].address, "sip:bob@in-media.duckdns.org:5080")
    }
}

@MainActor
final class PeerListModelTests: XCTestCase {
    private var settings: AccountSettings {
        var s = AccountSettings(); s.username = "alice"; s.password = "pw"
        return s
    }

    func testLeavesOutTheOwnAddress() async {
        let model = PeerListModel { _ in FakeFetcher(result: .success("sip:alice@h:5080 alice\nsip:bob@h:5080 bob\n")) }
        await model.refresh(settings)
        XCTAssertEqual(model.peers.map(\.user), ["bob"])
        XCTAssertNil(model.error)
        XCTAssertTrue(model.loaded)
    }

    func testAFailureKeepsTheLastList() async {
        var result: Result<String, PeerError> = .success("sip:bob@h:5080 bob\n")
        let model = PeerListModel { _ in FakeFetcher(result: result) }
        await model.refresh(settings)
        result = .failure(.network)
        await model.refresh(settings)
        XCTAssertEqual(model.peers.map(\.user), ["bob"])
        XCTAssertEqual(model.error, PeerError.network.text)
        result = .success("")
        await model.refresh(settings)
        XCTAssertTrue(model.peers.isEmpty)
        XCTAssertNil(model.error)
    }

    func testRefusedWithoutALoginAsksForOne() async {
        let model = PeerListModel { _ in FakeFetcher(result: .failure(.badLogin)) }
        await model.refresh(settings)   // no peer list user
        XCTAssertEqual(model.error, "The server refused your login for the list. Is its address right? (Settings > Advanced)")
        var s = settings; s.peerListUser = "list"; s.peerListPassword = "wrong"
        await model.refresh(s)
        XCTAssertEqual(model.error, PeerError.badLogin.text)
    }

    func testTheSipLoginIsUsedUnlessTheListHasItsOwn() throws {
        var s = settings; s.username = "alice"; s.password = "pw"
        let sip = try XCTUnwrap(PeerListModel.fetcher(s) as? URLSessionPeerFetcher)
        XCTAssertEqual(sip.user, "alice"); XCTAssertEqual(sip.password, "pw")
        XCTAssertTrue(sip.url.path.hasSuffix("/device/peers.txt"))
        s.peerListUser = "list"; s.peerListPassword = "other"
        let own = try XCTUnwrap(PeerListModel.fetcher(s) as? URLSessionPeerFetcher)
        XCTAssertEqual(own.user, "list"); XCTAssertEqual(own.password, "other")
    }

    func testOnlyHttpsAddressesAreFetched() {
        var s = settings; s.peerListUrl = "http://x/peers.txt"
        XCTAssertNil(PeerListModel.fetcher(s))
    }

    /// Needs ~/.sip/peers.env (SOFTPHONE_PEERS_URL/USER/PASSWORD) on the Mac; skipped without it.
    func testFetchesTheRealList() async throws {
        let home = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"] ?? NSHomeDirectory()
        let file = URL(fileURLWithPath: home).appendingPathComponent(".sip/peers.env")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: file.path), "no ~/.sip/peers.env")
        var values: [String: String] = [:]
        for line in try String(contentsOf: file).split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { values[parts[0]] = parts[1] }
        }
        var s = settings
        s.peerListUrl = try XCTUnwrap(values["SOFTPHONE_PEERS_URL"])
        s.peerListUser = try XCTUnwrap(values["SOFTPHONE_PEERS_USER"])
        s.peerListPassword = try XCTUnwrap(values["SOFTPHONE_PEERS_PASSWORD"])
        let model = PeerListModel()
        await model.refresh(s)
        XCTAssertNil(model.error)
        XCTAssertFalse(model.peers.isEmpty, "the real list is empty")
        XCTAssertFalse(model.peers.contains { $0.user == "alice" })
    }
}
