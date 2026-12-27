import Foundation
import Security

/// Small wrapper to keep login tokens in the iOS Keychain instead of plain storage.
enum KeychainStore {
    private static let service = "com.myhfguard.ios.session"

    static func save(_ data: Data, for key: String) {
        delete(key)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func load(_ key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Where the sign-in is kept. The tests use their own storage instead of the Keychain.
protocol SessionStorage: Sendable {
    func load() -> PatientSession?
    func save(_ session: PatientSession)
    func clear()
}

struct KeychainSessionStorage: SessionStorage {
    private static let key = "patientSession"
    private static let installedKey = "hasLaunched"

    /// The Keychain survives deleting the app, so a fresh install must start signed out.
    init(defaults: UserDefaults = .standard) {
        if !defaults.bool(forKey: Self.installedKey) {
            clear()
            defaults.set(true, forKey: Self.installedKey)
        }
    }

    func load() -> PatientSession? {
        KeychainStore.load(Self.key).flatMap { try? JSONDecoder().decode(PatientSession.self, from: $0) }
    }

    func save(_ session: PatientSession) {
        if let data = try? JSONEncoder().encode(session) { KeychainStore.save(data, for: Self.key) }
    }

    func clear() { KeychainStore.delete(Self.key) }
}
