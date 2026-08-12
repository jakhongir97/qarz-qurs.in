import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// The headers every request carries beyond auth and content negotiation, plus
/// the per-command `Idempotency-Key`.
///
/// These are not diagnostics. `X-Locale` decides which language the server
/// renders an acceptance document in, and the document's `content_hash` — the
/// value the client must echo back to accept — is computed over that ONE
/// language. Render under one locale and accept under another and the server
/// refuses: `409 cash_loan.document_hash_mismatch` on the cash-loan path,
/// `409 obligation_acceptance.document_hash_mismatch` on debts and expenses,
/// which since §0.0.7 are localized too. `X-Device-ID` and `X-App-Version` are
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

    /// The server now recognises `uz`, `ru` and `en` on every acceptance document
    /// (handoff §0.0.7), so the app asks for the language the user actually reads.
    ///
    /// It used to fold Russian onto `en`. That was a deliberate choice at the
    /// time — the obligation document was hardcoded English and the cash-loan
    /// document had no `ru` variant, so `ru` normalised silently to Uzbek, and
    /// English was judged the likelier of the two for a Russian reader. It was
    /// always a bad answer to a legal question: roughly half this market reads
    /// Russian first, and `content_hash` proved they had agreed to the English.
    ///
    /// Note the failure mode this fixes is **silent**. Leaving `ru → "en"` in
    /// place after the backend ships `ru` costs no error at all: the server
    /// renders and hashes the English document, the POST matches, everything
    /// returns 2xx, and Russian users keep signing English forever.
    ///
    /// Anything outside the three folds to `uz` server-side, not to English —
    /// `Language` is exactly these three, so that fallback never fires here.
    static func localeValue(
        for language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> String {
        switch language {
        case .uzbek: return "uz"
        // Handoff §0.0.21: `uz-Cyrl` is understood everywhere from 2026-08-12,
        // and §0.0.17 makes this header the only thing that sets
        // `users.last_locale` — which is what decides the language a push is
        // WRITTEN in. Cyrillic exists server-side for push bodies and the
        // support page; terms, privacy and acceptance documents answer in Latin
        // and say so through `display_locale`, so the fold is visible rather
        // than silent.
        case .uzbekCyrillic: return "uz-Cyrl"
        case .russian: return "ru"
        case .english: return "en"
        }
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

    /// Drops every stored key, except those whose intent begins with
    /// `keepingPrefix`.
    ///
    /// The exemption exists for intents that already name the user inside the
    /// key. The server scopes idempotency per `(user_id, key)`, so such a key
    /// cannot replay into another account — while dropping it costs the one
    /// defence a command has when its 201 was lost and the app is signed out
    /// before the retry: the next launch would mint a fresh key and write the
    /// row twice. Anything NOT namespaced by user must still go, which is why
    /// this is opt-in per prefix rather than a blanket keep.
    func clearAll(keepingPrefix: String? = nil) {
        lock.lock()
        defer { lock.unlock() }

        guard let keepingPrefix, !keepingPrefix.isEmpty else {
            defaults.removeObject(forKey: defaultsKey)
            return
        }

        let kept = storedKeys().filter { $0.key.hasPrefix(keepingPrefix) }
        if kept.isEmpty {
            defaults.removeObject(forKey: defaultsKey)
        } else {
            defaults.set(kept, forKey: defaultsKey)
        }
    }

    private func storedKeys() -> [String: String] {
        defaults.dictionary(forKey: defaultsKey) as? [String: String] ?? [:]
    }
}
