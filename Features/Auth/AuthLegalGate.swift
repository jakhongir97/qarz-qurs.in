import Foundation

// MARK: - The acceptance the welcome screen collects

/// What the user ticked on the welcome screen, before any token existed.
///
/// App Review guideline 1.2 requires the agreement to be presented *before*
/// registering or logging in, but nothing in the auth handshake can carry the
/// answer forward: `POST /auth/verify-otp` validates exactly `phone`, `otp`,
/// `code` (`VerifyPhoneOtpController.php:16-20`), and `POST /legal/acceptances`
/// sits inside the `identity.verified` group (`routes/api.php:79-81`), i.e.
/// behind MyID — the phone-only bearer that `verify-otp` mints cannot reach it.
/// The one route that accepts the triple with a phone-only token is
/// `POST /auth/myid/session` (`CreateMyIdSessionController.php:26-29,52-59`),
/// one step further on. So the tick is parked here, survives the relaunch that
/// an SMS round trip invites, and is redeemed on step 3.
struct PreAuthLegalAcceptance: Codable, Hashable {
    let code: String
    let version: String
    /// `nil` when the copy the user read came out of the bundle rather than off
    /// the server. The hash is a sha256 of the server's own encoded payload
    /// (`SyncLegalDocumentsFromConfigAction.php:161-175`), so an offline copy
    /// cannot produce one, and inventing a value earns `size:64` validation or
    /// `legal.document_hash_mismatch`
    /// (`EnsureRequiredLegalDocumentsAcceptedAction.php:62-68`). Absent is a
    /// legal payload: the server treats an empty `content_hash` as "not
    /// supplied" and checks only code and version.
    let contentHash: String?
    let acceptedAt: Date

    enum CodingKeys: String, CodingKey {
        case code, version
        case contentHash = "content_hash"
        case acceptedAt = "accepted_at"
    }

    init(document: LegalDocument, acceptedAt: Date = Date()) {
        self.code = document.code
        self.version = document.version
        self.contentHash = BundledLegalTerms.isBundled(document) ? nil : document.contentHash
        self.acceptedAt = acceptedAt
    }

    /// Whether this record vouches for the document the server is now asking
    /// about. Version is the server's own discriminator for a required
    /// re-acceptance (`EnsureRequiredLegalDocumentsAcceptedAction.php:56-61`
    /// answers a stale one with `legal.document_version_stale`), so a bumped
    /// version correctly stops matching and the user is asked again.
    func vouchesFor(_ document: LegalDocument) -> Bool {
        guard code == document.code, version == document.version else { return false }
        // An offline copy can only ever vouch for code and version; it never
        // saw the body the server is hashing.
        guard let contentHash else { return true }
        return contentHash == document.contentHash
    }
}

/// Where the welcome gate's copy came from. Rendered, not just logged: a reader
/// agreeing to a cached document is entitled to know it is cached.
enum PreAuthLegalSource: String, Hashable {
    /// Nothing fetched yet — the gate is still loading.
    case pending
    /// `GET /legal/required?context=auth` answered.
    case server
    /// The fetch failed and `BundledLegalTerms` is on screen instead.
    case bundled
}

/// The welcome tick, across the relaunch that an SMS round trip invites.
///
/// `UserDefaults` rather than the keychain, for the same reason as the pending
/// phone challenge above it in `AuthViewModel`: `SessionTokenStore` is
/// session-scoped and both `AppState.login` and `beginOnboardingSession` bump
/// `sessionRevision`, which is precisely the transition this record has to
/// outlive. Non-sensitive by construction — a document code, a version string
/// and a digest of public text, never a phone number or a code.
enum PreAuthLegalAcceptanceStore {
    private static let storageKey = "auth.preAuthLegalAcceptances"

    static func load(defaults: UserDefaults = .standard) -> [PreAuthLegalAcceptance] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        // A decode failure here is a format change, not a user action: drop the
        // record rather than let a half-read tick authorise anything.
        guard let stored = try? JSONDecoder().decode([PreAuthLegalAcceptance].self, from: data) else {
            defaults.removeObject(forKey: storageKey)
            return []
        }
        return stored
    }

    static func save(_ acceptances: [PreAuthLegalAcceptance], defaults: UserDefaults = .standard) {
        guard !acceptances.isEmpty, let data = try? JSONEncoder().encode(acceptances) else {
            defaults.removeObject(forKey: storageKey)
            return
        }
        defaults.set(data, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

// MARK: - The offline copy

/// The agreement compiled into the binary, shown when `GET /legal/required`
/// cannot be reached.
///
/// The gate must never become skippable because the network is bad. A reviewer
/// on a hotel Wi-Fi who reaches the phone field without having been shown an
/// agreement is a re-rejection under 1.2, and build 47 was already rejected for
/// having no agreement before sign-in at all. So a failed fetch shows this and
/// still demands the tick.
///
/// **Display only.** The body, summary and acceptance text are transcribed from
/// `config/legal.php` (`documents.qarz_qurs_terms`) on wepay `origin/dev`, but
/// the server copy always wins: whenever `/legal/required` answers, its
/// documents replace these, and the only payload ever POSTed back is the
/// server's own (`LegalDocument.acceptedRequest`). Nothing here is hashable
/// into something `AcceptLegalDocumentsController.php:30` would take.
enum BundledLegalTerms {
    /// The version this text was transcribed at (`config/legal.php:19`,
    /// `LEGAL_QARZ_QURS_TERMS_VERSION` default). Deliberately the real string:
    /// if the server is reachable at step 3 and still on this version, the
    /// welcome tick carries forward; once it bumps, `vouchesFor` stops matching
    /// and the user is asked again against the text that actually applies.
    static let version = "2026-08-05"

    static let code = "qarz_qurs_terms"

    /// Stands in for `content_hash`, which is non-optional on `LegalDocument`
    /// and is a 64-char sha256 everywhere it is real. Any value here would fail
    /// the server's `size:64` rule, so this one is named to be obviously not a
    /// hash and is stripped before anything is sent (`PreAuthLegalAcceptance.init`).
    static let unavailableContentHash = "bundled_offline_copy"

    static func isBundled(_ document: LegalDocument) -> Bool {
        document.contentHash == unavailableContentHash
    }

    static var document: LegalDocument {
        LegalDocument(
            code: code,
            type: "public_offer",
            version: version,
            title: "Qarz-Qurs Public Offer and Personal Data Consent",
            acceptanceText: "By continuing, I confirm that I have read and agree to the Qarz-Qurs Public Offer, the zero-tolerance rules on objectionable content, and the Personal Data Consent.",
            summary: [
                "I agree to the Qarz-Qurs public offer and app terms.",
                "I agree that Qarz-Qurs has zero tolerance for objectionable content and abusive users, and that my account may be suspended or terminated for a breach.",
                "I agree that Qarz-Qurs may process my personal data, identity details, photos, and liveness data to verify identity and keep the service secure.",
                "I agree that verified information may be used for account access, transfers, payment confirmations, debts, expenses, borrow requests, support, fraud prevention, and compliance."
            ],
            bodyFormat: "markdown",
            body: body,
            contentHash: unavailableContentHash,
            requiresReacceptance: true,
            effectiveAt: nil,
            publishedAt: nil
        )
    }

    /// Transcribed verbatim from `config/legal.php` `documents.qarz_qurs_terms.body`
    /// on wepay `origin/dev`. The "Objectionable content and abusive behaviour"
    /// section is the clause App Review guideline 1.2 asks to see before sign-in.
    private static let body = """
    # Qarz-Qurs Public Offer and Personal Data Consent

    By continuing, the user confirms that they have read and agree to this public offer and consent.

    ## Objectionable content and abusive behaviour

    Qarz-Qurs has zero tolerance for objectionable content and for abusive users.

    The user agrees not to submit, transmit, or display any content that is offensive, obscene, hateful, threatening, harassing, defamatory, sexually explicit, or that promotes violence or discrimination, and not to harass, threaten, or abuse any other user through this application — including in obligation titles, notes, group names, and their own display name.

    Any user may report content and may block another user. Reported content is reviewed and, where it breaches these terms, removed within 24 hours, and the account responsible for it is suspended or terminated. Qarz-Qurs may remove content and terminate accounts for a breach of this section without notice and at its sole discretion.

    Blocking another user hides that user's written content and prevents new records between the two accounts. It does not delete or alter existing financial records: amounts, dates, and balances are preserved, because they are the evidence both parties rely on.

    ## Personal data

    Qarz-Qurs may process the user's personal data to provide the service, verify identity, protect accounts, support debts, expenses, borrow requests, cash payment confirmations, future transfers, fraud prevention, support, and legal compliance.

    Personal data may include phone number, legal name, date of birth, gender, PINFL or similar identification number, identity document data, profile details returned by identity providers, device and session metadata, app activity, payment/debt/expense records, and support communication.

    For identity verification, Qarz-Qurs may use third-party identity providers such as MyID. The user agrees that photos, face/liveness checks, biometric verification results, comparison scores, and related verification metadata may be collected, processed, received, stored, and used to confirm identity and authorize sensitive actions.

    Qarz-Qurs may use verified identity details and liveness results for account creation, account recovery, transfer and payment confirmations, security checks, dispute handling, anti-fraud controls, and compliance checks.

    The user may request information about their data, request correction of inaccurate data, and request account deletion where allowed by law and by unresolved financial obligations. Qarz-Qurs may keep records that are required for audit, financial history, dispute resolution, fraud prevention, or legal compliance.

    Qarz-Qurs may update these terms. If a new required version is published, the user must accept the new version before continuing to use protected app features.
    """
}
