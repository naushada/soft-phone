import Foundation
import Security

/// Where the settings are kept between runs.
protocol SettingsStore {
    func load() -> AccountSettings
    func save(_ settings: AccountSettings)
}

/// Settings in UserDefaults, the two passwords in the Keychain (this device only).
final class KeychainSettingsStore: SettingsStore {
    private let defaults: UserDefaults
    private let service: String
    private let key = "account-settings"

    init(defaults: UserDefaults = .standard, service: String = "org.inmedia.softphone") {
        self.defaults = defaults
        self.service = service
    }

    func load() -> AccountSettings {
        var s = AccountSettings()
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode(AccountSettings.self, from: data) {
            s = saved
        }
        s.password = secret("sip-password") ?? ""
        s.peerListPassword = secret("peerlist-password") ?? ""
        return s
    }

    func save(_ settings: AccountSettings) {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: key) }
        setSecret(settings.password, "sip-password")
        setSecret(settings.peerListPassword, "peerlist-password")
    }

    private func query(_ name: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: name]
    }

    private func secret(_ name: String) -> String? {
        var q = query(name)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func setSecret(_ value: String, _ name: String) {
        SecItemDelete(query(name) as CFDictionary)
        guard !value.isEmpty else { return }
        var q = query(name)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
