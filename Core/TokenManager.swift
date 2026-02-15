
import Foundation
import Security

final class TokenManager {
    static let shared = TokenManager()

    private let legacyDefaultsKey = "auth_token"
    private let account = "session_token"
    private let service: String

    private init() {
        self.service = Bundle.main.bundleIdentifier ?? "uz.qarz-qurs.in"
        migrateLegacyTokenIfNeeded()
    }

    func saveToken(_ token: String) {
        guard let data = token.data(using: .utf8) else { return }

        deleteKeychainToken()

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        if status == errSecSuccess {
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return
        }

        // Keep a fallback copy only when Keychain write fails.
        UserDefaults.standard.set(token, forKey: legacyDefaultsKey)
    }

    func getToken() -> String? {
        if let token = readKeychainToken() {
            return token
        }

        if let legacyToken = UserDefaults.standard.string(forKey: legacyDefaultsKey), !legacyToken.isEmpty {
            saveToken(legacyToken)
            return legacyToken
        }

        return nil
    }

    func clearToken() {
        deleteKeychainToken()
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
    }

    var isLoggedIn: Bool {
        getToken() != nil
    }

    private func migrateLegacyTokenIfNeeded() {
        guard readKeychainToken() == nil else { return }
        guard let legacyToken = UserDefaults.standard.string(forKey: legacyDefaultsKey), !legacyToken.isEmpty else { return }
        saveToken(legacyToken)
    }

    private func readKeychainToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let token = String(data: data, encoding: .utf8),
              !token.isEmpty else {
            return nil
        }
        return token
    }

    private func deleteKeychainToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
