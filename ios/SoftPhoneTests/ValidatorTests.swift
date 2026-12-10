import XCTest
@testable import SoftPhone

final class ValidatorTests: XCTestCase {
    private func valid() -> AccountSettings {
        var s = AccountSettings()
        s.username = "alice"; s.password = "pw 123"
        return s
    }

    func testDefaultsWithUserAndPasswordAreValid() {
        XCTAssertTrue(Validator.validate(valid()).isEmpty)
    }

    func testFields() {
        var s = valid(); s.server = "http://x"
        XCTAssertNotNil(Validator.validate(s)[.server])
        s = valid(); s.username = "Alice"
        XCTAssertNotNil(Validator.validate(s)[.username])
        s = valid(); s.password = ""
        XCTAssertNotNil(Validator.validate(s)[.password])
        s = valid(); s.password = "caf\u{e9}"
        XCTAssertNotNil(Validator.validate(s)[.password])
        s = valid(); s.password = String(repeating: "a", count: 65)
        XCTAssertNotNil(Validator.validate(s)[.password])
        s = valid(); s.displayName = "a\"b"
        XCTAssertNotNil(Validator.validate(s)[.displayName])
        s = valid(); s.port = "70000"
        XCTAssertNotNil(Validator.validate(s)[.port])
        s = valid(); s.expirySeconds = "30"
        XCTAssertNotNil(Validator.validate(s)[.expiry])
        s = valid(); s.peerListUrl = "http://x/peers.txt"
        XCTAssertNotNil(Validator.validate(s)[.peerListUrl])
    }

    func testPasswordsAreNotStoredWithTheSettings() throws {
        var s = valid(); s.peerListPassword = "other"
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        XCTAssertFalse(json.contains("pw 123"))
        XCTAssertFalse(json.contains("other"))
    }
}

final class ConfirmTests: XCTestCase {
    final class MemoryStore: SettingsStore {
        var saved: AccountSettings?
        func load() -> AccountSettings { saved ?? AccountSettings() }
        func save(_ settings: AccountSettings) { saved = settings }
    }

    @MainActor func testOKWithValidFieldsSavesAndRegisters() {
        let store = MemoryStore()
        var applied: [AccountSettings] = []
        let model = SettingsModel(store: store, onApply: { applied.append($0) })
        model.edit(.username) { $0.username = "alice" }
        model.edit(.password) { $0.password = "pw" }
        XCTAssertTrue(model.confirm())
        XCTAssertEqual(store.saved?.username, "alice")
        XCTAssertEqual(store.saved?.registerEnabled, true)
        XCTAssertEqual(applied.last?.registerEnabled, true)
    }

    @MainActor func testOKWithABadFieldShowsTheErrorsAndSavesNothing() {
        let store = MemoryStore()
        let model = SettingsModel(store: store, onApply: { _ in })
        model.edit(.username) { $0.username = "alice" }   // no password
        XCTAssertFalse(model.confirm())
        XCTAssertNil(store.saved)
        XCTAssertNotNil(model.shownProblem(.password))
        XCTAssertFalse(model.settings.registerEnabled)
    }
}
