import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// The headers every request carries beyond auth and content negotiation, plus
/// the per-command `Idempotency-Key`.
///
/// These are not diagnostics. `X-Locale` decides which language the server
/// renders a cash-loan acceptance document in, and the document's `content_hash`
/// — the value the client must echo back to accept — is computed over that one
/// language (`BuildCashLoanAcceptanceDocumentAction.php:409-431`). Render under
/// one locale and accept under another and the server answers
/// `409 cash_loan.document_hash_mismatch`. `X-Device-ID` and `X-App-Version` are
/// written into the permanent acceptance evidence beside the signature
/// (`AcceptAndHandOverBorrowRequestCashController.php:53-60`).
enum APIClientHeaders {
    static let idempotencyKey = "Idempotency-Key"
    static let locale = "X-Locale"
    static let deviceID = "X-Device-ID"
    static let appVersion = "X-App-Version"
    static let platform = "X-Platform"
    static let appBuild = "X-App-Build"
    static let osVersion = "X-OS-Version"
    static let correlationID = "X-Correlation-ID"

    /// The server recognises exactly `uz` and `en`; `normalizeLocale`
    /// (`BuildCashLoanAcceptanceDocumentAction.php:466-471`) folds everything
    /// else to `uz` without saying so.
    ///
    /// Russian therefore has no document of its own, and the choice is which of
    /// the two the app asks for on a Russian reader's behalf. It asks for
    /// English, matching the fallback order the transport already uses for
    /// `Accept-Language` (`APIClient.acceptLanguageHeader`), where `ru` degrades
    /// to `en` before `uz`. This is a legal-consent decision, not a cosmetic
    /// one: it is the text the user signs. A Russian presentation has been
    /// raised with the backend.
    static func localeValue(
        for language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> String {
        switch language {
        case .uzbek: return "uz"
        case .english, .russian: return "en"
        }
    }

    /// Whether the acceptance document the user is about to sign is rendered in
    /// a language other than the one they chose. Screens that present a document
    /// use this to add a note, rather than silently showing foreign legal text.
    static func documentLanguageDiffersFromApp(
        language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> Bool {
        language == .russian
    }

    static var deviceIDValue: String? {
#if canImport(UIKit)
        UIDevice.current.identifierForVendor?.uuidString
#else
        nil
#endif
    }

    static var appVersionValue: String? {
        trimmedInfoValue("CFBundleShortVersionString")
    }

    static var appBuildValue: String? {
        trimmedInfoValue("CFBundleVersion")
    }

    static var osVersionValue: String? {
#if canImport(UIKit)
        UIDevice.current.systemVersion
#else
        nil
#endif
    }

    static let platformValue = "ios"

    private static func trimmedInfoValue(_ key: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The standing set, applied to every request. `X-Locale` is always present
    /// so no call site can forget it on the one round trip where forgetting it
    /// costs a 409.
    static func standingHeaders(
        language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> [String: String] {
        var headers: [String: String] = [
            locale: localeValue(for: language),
            platform: platformValue
        ]
        if let deviceIDValue { headers[deviceID] = deviceIDValue }
        if let appVersionValue { headers[appVersion] = appVersionValue }
        if let appBuildValue { headers[appBuild] = appBuildValue }
        if let osVersionValue { headers[osVersion] = osVersionValue }
        return headers
    }
}

/// One idempotency key per *user intent*, not per HTTP attempt.
///
/// `CashLoanIdempotency::keyFromRequest` (`CashLoanIdempotency.php:26-37`) reads
/// only the header and rejects anything that is not a UUID, so a missing key is
/// a 422 no retry can clear. Reusing a key with the *same* payload replays the
/// original result (`idempotent_replay: true`, HTTP 200); reusing it with a
/// *different* payload is `409 cash_loan.idempotency_key_reused`. Both of those
/// are the safe outcomes — the unsafe one is a fresh key per tap, which lets two
/// taps of Confirm receipt write two obligations.
///
/// So the key must survive the retry, the sheet dismissal and the relaunch, and
/// may only be discarded once the command has definitively resolved. This
/// mirrors `ExecuteIdempotencyStore` (`Features/Payments/PayDomainSupport.swift`),
/// which does the same job for `POST /pay`.
final class CashLoanIdempotencyStore {
    static let shared = CashLoanIdempotencyStore()

    private let defaults: UserDefaults
    private let defaultsKey = "cash_loan_idempotency_keys_v1"
    private let lock = NSLock()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// `intent` must identify the logical command *and* its payload — two
    /// different disputes on the same handover are two intents, while tapping
    /// Confirm receipt twice on the same handover is one.
    func key(for intent: String) -> String {
        lock.lock()
        defer { lock.unlock() }

        var stored = storedKeys()
        if let existing = stored[intent], UUID(uuidString: existing) != nil {
            return existing
        }

        let minted = UUID().uuidString.lowercased()
        stored[intent] = minted
        defaults.set(stored, forKey: defaultsKey)
        return minted
    }

    /// Call only when the command has resolved — a 2xx, or a refusal that
    /// retrying cannot fix. Never on a network failure or a 429.
    func clear(for intent: String) {
        lock.lock()
        defer { lock.unlock() }

        var stored = storedKeys()
        guard stored.removeValue(forKey: intent) != nil else { return }
        defaults.set(stored, forKey: defaultsKey)
    }

    func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        defaults.removeObject(forKey: defaultsKey)
    }

    private func storedKeys() -> [String: String] {
        defaults.dictionary(forKey: defaultsKey) as? [String: String] ?? [:]
    }
}
