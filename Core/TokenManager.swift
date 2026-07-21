
import Foundation
import Security

final class TokenManager {
    static let shared = TokenManager()

    private let legacyDefaultsKey = "auth_token"
    private let account = "session_token"
    private let service: String
    private let tokenLock = NSLock()

    private init() {
        self.service = Bundle.main.bundleIdentifier ?? "uz.qarz-qurs.in"
        migrateLegacyTokenIfNeeded()
    }

    @discardableResult
    func saveToken(_ token: String) -> Bool {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        return saveTokenLocked(token)
    }

    func getToken() -> String? {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        return getTokenLocked()
    }

    func clearToken() {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        clearTokenLocked()
    }

    @discardableResult
    func clearToken(ifMatches expectedToken: String?) -> Bool {
        tokenLock.lock()
        defer { tokenLock.unlock() }

        let normalizedExpected = expectedToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        let expected = normalizedExpected?.isEmpty == false ? normalizedExpected : nil
        guard getTokenLocked() == expected else { return false }
        clearTokenLocked()
        return true
    }

    var isLoggedIn: Bool {
        getToken() != nil
    }

    private func saveTokenLocked(_ token: String) -> Bool {
        guard !token.isEmpty, let data = token.data(using: .utf8) else { return false }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data
        ]

        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
        if status == errSecSuccess {
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return true
        }
        return false
    }

    private func getTokenLocked() -> String? {
        if let token = readKeychainToken() {
            return token
        }

        if let legacyToken = UserDefaults.standard.string(forKey: legacyDefaultsKey), !legacyToken.isEmpty {
            UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
            return saveTokenLocked(legacyToken) ? legacyToken : nil
        }

        return nil
    }

    private func clearTokenLocked() {
        deleteKeychainToken()
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
    }

    private func migrateLegacyTokenIfNeeded() {
        guard readKeychainToken() == nil else { return }
        guard let legacyToken = UserDefaults.standard.string(forKey: legacyDefaultsKey), !legacyToken.isEmpty else { return }
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        _ = saveToken(legacyToken)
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
