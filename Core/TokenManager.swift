
import Foundation
import Security

final class TokenManager {
    static let shared = TokenManager()

    private let legacyDefaultsKey = "auth_token"
    private let account = "session_token"
    private let installIDAccount = "session_install_id"
    private let installIDDefaultsKey = "qq_session_install_id"
    private let pendingChallengePhoneAccount = "pending_challenge_phone"
    private let service: String
    private let tokenLock = NSLock()

    private init() {
        self.service = Bundle.main.bundleIdentifier ?? "uz.qarz-qurs.in"
        migrateLegacyTokenIfNeeded()
        tokenLock.lock()
        reconcileInstallBindingLocked()
        tokenLock.unlock()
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
            bindInstallIdentityLocked()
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
        deleteKeychainInstallID()
        UserDefaults.standard.removeObject(forKey: legacyDefaultsKey)
        UserDefaults.standard.removeObject(forKey: installIDDefaultsKey)
    }

    // MARK: - Fresh-install protection
    //
    // Keychain items survive an app uninstall but UserDefaults does not. Without this, a
    // Sanctum token left in the Keychain by a previous installation would silently
    // auto-authenticate whoever reinstalls the app on the same device. We bind each session
    // to a random install identity stored in BOTH the Keychain and UserDefaults. On launch,
    // a surviving Keychain token whose install identity is absent from UserDefaults means
    // UserDefaults was wiped by a reinstall, so the token belongs to a previous install and
    // is discarded (forcing OTP + MyID re-authentication).

    private func bindInstallIdentityLocked() {
        let id = readKeychainInstallID() ?? UUID().uuidString
        writeKeychainInstallID(id)
        UserDefaults.standard.set(id, forKey: installIDDefaultsKey)
    }

    private func reconcileInstallBindingLocked() {
        switch probeKeychainToken() {
        case .inaccessible:
            // The Keychain is momentarily unreadable (e.g. a background launch before the
            // first unlock after a reboot, when AfterFirstUnlock items are protected). Take
            // no destructive action: a transient "inaccessible" must never be mistaken for
            // "no token" and unbind an otherwise-valid session.
            return
        case .notFound:
            // Genuinely no protected token: clear any orphaned binding so login starts clean.
            deleteKeychainInstallID()
            UserDefaults.standard.removeObject(forKey: installIDDefaultsKey)
            return
        case .found:
            break
        }

        let keychainID = readKeychainInstallID()
        let defaultsID = UserDefaults.standard.string(forKey: installIDDefaultsKey)

        if keychainID == nil {
            // Session established before install-binding existed (or via legacy migration):
            // adopt the current install rather than punishing an in-place app update.
            bindInstallIdentityLocked()
            return
        }

        if defaultsID != keychainID {
            // UserDefaults was wiped while the Keychain token survived -> fresh install.
            clearTokenLocked()
        }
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

    private enum KeychainProbe { case found, notFound, inaccessible }

    /// Probes the token item using the same query shape as the real read, so the
    /// accessibility semantics match. Distinguishes "not found" from "currently unreadable".
    private func probeKeychainToken() -> KeychainProbe {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            if let data = item as? Data, !data.isEmpty {
                return .found
            }
            // A legacy UserDefaults token would have been migrated into the Keychain by init
            // before reconcile runs; if that path found one, it's already a Keychain item.
            return .notFound
        case errSecItemNotFound:
            return .notFound
        default:
            // errSecInteractionNotAllowed and similar: item state is indeterminate.
            return .inaccessible
        }
    }

    private func readKeychainInstallID() -> String? {
        readKeychainString(account: installIDAccount)
    }

    private func writeKeychainInstallID(_ value: String) {
        writeKeychainString(value, account: installIDAccount)
    }

    private func deleteKeychainInstallID() {
        deleteKeychainItem(account: installIDAccount)
    }

    // MARK: - Pending phone challenge

    /// The phone number of an OTP challenge that must outlive the process.
    ///
    /// Keychain rather than UserDefaults: the number is PII that sits on disk
    /// for the life of the challenge, and UserDefaults is a plaintext plist.
    /// Same protection class as the session token. The non-sensitive halves of
    /// the challenge — expiry and resend date — stay in UserDefaults beside the
    /// key this replaced (`AuthViewModel.storedPhoneChallenge`).
    func savePendingChallengePhone(_ phone: String) {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        writeKeychainString(phone, account: pendingChallengePhoneAccount)
    }

    func getPendingChallengePhone() -> String? {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        return readKeychainString(account: pendingChallengePhoneAccount)
    }

    func clearPendingChallengePhone() {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        deleteKeychainItem(account: pendingChallengePhoneAccount)
    }

    // MARK: - Generic string items

    private func readKeychainString(account: String) -> String? {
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
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else {
            return nil
        }
        return value
    }

    private func writeKeychainString(_ value: String, account: String) {
        guard let data = value.data(using: .utf8) else { return }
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
    }

    private func deleteKeychainItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
