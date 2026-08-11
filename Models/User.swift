
import Foundation

// MARK: - Auth

struct OTPRequest: Codable, Hashable {
    let phone: String
}

struct OTPRequestPayload: Codable, Hashable {
    let phone: String
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case expiresAt = "expires_at"
    }
}

struct OTPVerificationRequest: Codable, Hashable {
    let phone: String
    let code: String
}

struct OTPVerificationPayload: Codable, Hashable {
    let token: String
    let user: User
}

struct AcceptedLegalDocumentRequest: Codable, Hashable {
    let code: String
    let version: String
    let contentHash: String

    enum CodingKeys: String, CodingKey {
        case code, version
        case contentHash = "content_hash"
    }
}

/// `POST /legal/acceptances` (handoff §13.5).
///
/// Carries `device_id` / `app_version` / `locale` in the BODY, and has to: §1.1 is
/// explicit that this route — like the four debt/expense participant decisions —
/// ignores the `X-Device-ID` and `X-App-Version` headers the transport puts on
/// every request, and reads only the body fields. Only the three cash-loan
/// commands read them as headers. Without these three keys the acceptance row is
/// written with null evidence, on the one record whose entire purpose is evidence
/// — and §0.3 makes that the common path rather than a rare one, because the terms
/// version bumped to `2026-08-05` and every existing user re-accepts.
struct LegalAcceptanceRequest: Codable, Hashable {
    let acceptedLegalDocuments: [AcceptedLegalDocumentRequest]
    let deviceId: String?
    let appVersion: String?
    let locale: String?

    init(
        acceptedLegalDocuments: [AcceptedLegalDocumentRequest],
        deviceId: String? = APIClientHeaders.deviceIDValue,
        appVersion: String? = APIClientHeaders.appVersionValue,
        // The same value `X-Locale` carries, so the acceptance row and the request
        // log agree on which language the signer was actually reading.
        locale: String? = APIClientHeaders.localeValue()
    ) {
        self.acceptedLegalDocuments = acceptedLegalDocuments
        self.deviceId = deviceId
        self.appVersion = appVersion
        self.locale = locale
    }

    enum CodingKeys: String, CodingKey {
        case locale
        case acceptedLegalDocuments = "accepted_legal_documents"
        case deviceId = "device_id"
        case appVersion = "app_version"
    }
}

struct LegalRequiredPayload: Codable, Hashable {
    let context: String
    let acceptanceRequired: Bool
    let requiredDocuments: [LegalDocument]
    let currentRequiredDocuments: [LegalDocument]?

    enum CodingKeys: String, CodingKey {
        case context
        case acceptanceRequired = "acceptance_required"
        case requiredDocuments = "required_documents"
        case currentRequiredDocuments = "current_required_documents"
    }
}

struct LegalDocument: Codable, Identifiable, Hashable {
    let code: String
    let type: String?
    let version: String
    let title: String
    let acceptanceText: String?
    let summary: [String]?
    let bodyFormat: String?
    let body: String?
    let contentHash: String
    let requiresReacceptance: Bool?
    let effectiveAt: String?
    let publishedAt: String?

    var id: String { "\(code)-\(version)-\(contentHash)" }

    enum CodingKeys: String, CodingKey {
        case code, type, version, title, summary, body
        case acceptanceText = "acceptance_text"
        case bodyFormat = "body_format"
        case contentHash = "content_hash"
        case requiresReacceptance = "requires_reacceptance"
        case effectiveAt = "effective_at"
        case publishedAt = "published_at"
    }

    var acceptedRequest: AcceptedLegalDocumentRequest {
        AcceptedLegalDocumentRequest(code: code, version: version, contentHash: contentHash)
    }

    /// The body ready for `Text`. Every document the server ships is authored in
    /// markdown (`body_format`), so rendering `body` as a plain string printed the
    /// `#` and `**` marks verbatim. Parsed one paragraph at a time on purpose:
    /// parsing the whole document in a single call folds the blank lines between
    /// paragraphs into one unbroken run.
    var renderableBody: AttributedString? {
        guard let trimmed = body?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        guard bodyFormat?.lowercased() == "markdown" else {
            return AttributedString(trimmed)
        }

        var rendered = AttributedString()
        for block in trimmed.components(separatedBy: "\n\n") {
            let paragraph = block.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !paragraph.isEmpty else { continue }
            if !rendered.characters.isEmpty {
                rendered.append(AttributedString("\n\n"))
            }
            rendered.append((try? AttributedString(markdown: paragraph)) ?? AttributedString(paragraph))
        }
        return rendered.characters.isEmpty ? AttributedString(trimmed) : rendered
    }
}

struct AcceptedLegalDocument: Codable, Hashable {
    let code: String
    let version: String
    let title: String?
    let contentHash: String
    let acceptedAt: String?
    let context: String?

    enum CodingKeys: String, CodingKey {
        case code, version, title, context
        case contentHash = "content_hash"
        case acceptedAt = "accepted_at"
    }
}

struct LegalAcceptanceSnapshot: Codable, Hashable {
    let acceptedDocuments: [AcceptedLegalDocument]

    enum CodingKeys: String, CodingKey {
        case acceptedDocuments = "accepted_documents"
    }
}

struct MyIDSessionRequest: Codable, Hashable {
    let acceptedLegalDocuments: [AcceptedLegalDocumentRequest]
    let birthDate: String?
    let deviceId: String?
    let appVersion: String?
    let locale: String?
    let isResident: Bool?
    let passData: String?
    let threshold: Double?

    enum CodingKeys: String, CodingKey {
        case locale, threshold
        case acceptedLegalDocuments = "accepted_legal_documents"
        case birthDate = "birth_date"
        case deviceId = "device_id"
        case appVersion = "app_version"
        case isResident = "is_resident"
        case passData = "pass_data"
    }

    init(
        acceptedLegalDocuments: [AcceptedLegalDocumentRequest],
        birthDate: String? = nil,
        deviceId: String? = nil,
        appVersion: String? = nil,
        locale: String? = nil,
        isResident: Bool? = nil,
        passData: String? = nil,
        threshold: Double? = nil
    ) {
        self.acceptedLegalDocuments = acceptedLegalDocuments
        self.birthDate = birthDate
        self.deviceId = deviceId
        self.appVersion = appVersion
        self.locale = locale
        self.isResident = isResident
        self.passData = passData
        self.threshold = threshold
    }
}

struct MyIDSessionPayload: Codable, Hashable {
    let correlationId: String?
    let verificationId: String
    let provider: String?
    let status: Int?
    let requestedAt: String?
    let legal: LegalAcceptanceSnapshot?
    let sdk: MyIDSDKSession

    enum CodingKeys: String, CodingKey {
        case provider, status, legal, sdk
        case correlationId = "correlation_id"
        case verificationId = "verification_id"
        case requestedAt = "requested_at"
    }
}

struct MyIDSDKSession: Codable, Hashable {
    let provider: String?
    let sessionId: String
    let clientHash: String?
    let clientHashId: String?
    let environment: String?
    let flow: String?
    let expiresInSeconds: Int?

    enum CodingKeys: String, CodingKey {
        case provider, flow, environment
        case sessionId = "session_id"
        case clientHash = "client_hash"
        case clientHashId = "client_hash_id"
        case expiresInSeconds = "expires_in_seconds"
    }
}

enum MyIDSDKEnvironmentPolicy {
    enum Environment: Equatable {
        case debug
        case production
    }

    static func resolved(_ rawValue: String?) -> Environment? {
        switch rawValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "debug", "dev", "sandbox", "test", "testing": .debug
        case "production", "prod": .production
        default: nil
        }
    }

    static func isProduction(_ rawValue: String?) -> Bool {
        resolved(rawValue) == .production
    }
}

enum MyIDSDKLaunchFailure: String, Equatable {
    case missingSessionId = "missing_session_id"
    case missingClientHash = "missing_client_hash"
    case missingClientHashId = "missing_client_hash_id"
    case unsupportedEnvironment = "unsupported_environment"

    var messageKey: String {
        switch self {
        case .missingSessionId:
            "auth_myid_session_missing"
        case .missingClientHash, .missingClientHashId:
            "auth_myid_configuration_missing"
        case .unsupportedEnvironment:
            "auth_myid_environment_invalid"
        }
    }
}

enum MyIDSDKSessionPolicy {
    static func launchFailure(for session: MyIDSDKSession) -> MyIDSDKLaunchFailure? {
        guard normalized(session.sessionId) != nil else { return .missingSessionId }
        guard normalized(session.clientHash) != nil else { return .missingClientHash }
        guard normalized(session.clientHashId) != nil else { return .missingClientHashId }
        guard MyIDSDKEnvironmentPolicy.resolved(session.environment) != nil else {
            return .unsupportedEnvironment
        }
        return nil
    }

    static func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }
}

/// The backend's stable machine codes this flow has to *act* on rather than merely
/// show (§2.2, §2.4, §2.5). Behaviour is decided off the code — `message` is English
/// prose the server may reword at any time.
enum AuthServerErrorCode: String, CaseIterable {
    case otpAttemptsExceeded = "auth.otp_attempts_exceeded"
    case otpResendCooldown = "auth.otp_resend_cooldown"
    case rateLimited = "auth.rate_limited"
    case phoneConfirmationRequired = "auth.phone_confirmation_required"
    case pinflConflict = "identity.profile.pinfl_conflict"
    case pinflAlreadyLinked = "identity.profile.pinfl_already_linked"
    /// 409 from `CompleteMyIdVerificationAction.php:542-551` — a VERIFIED account
    /// whose `pinfl` column is null. An operator-only condition (current code cannot
    /// create it: VERIFIED is assigned at `:227`, after the `:286-292` null guard),
    /// so it belongs with the terminal answers rather than with a live retry that
    /// would spend another face scan on a state no scan can change.
    case existingPinflMissing = "identity.profile.existing_pinfl_missing"
    case codeAlreadyUsed = "identity.verification.code_already_used"
    /// 403 from any route once the account row stops being ACTIVE (§2.2, §2.5).
    ///
    /// Reachable from MyID completion, not just from sign-in: an account can be
    /// blocked, suspended or deleted between `verify-otp` and the scan, and the
    /// answer then is the same one — no number of retries changes a status only
    /// an operator can set.
    case userInactive = "auth.user_inactive"

    /// Reads the code straight off the transport's typed payload.
    ///
    /// This deliberately does NOT look at any rendered sentence. It used to scan
    /// `errorDescription` for the code the old transport appended as "… [code]",
    /// but `errorDescription` now returns a *localized* sentence resolved from the
    /// code — so the dotted code is nowhere in it and every match silently failed,
    /// taking the whole terminal-failure and token-reset layer with it. There is
    /// no sentence to parse; only the payload is authoritative.
    init?(error: Error) {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError,
              let code = payload.code,
              let match = Self(rawValue: code.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        self = match
    }
}

/// A failure that carries the server's own `retry_after` (seconds).
///
/// **Every** 429 in the API carries one now, in a `Retry-After` header and a
/// `retry_after` body field alike — including `auth.rate_limited` and
/// `moderation.report_rate_limited`, the two limiters that used to drop it
/// (handoff §0.0 ask 3, §1.4, §2.1). The local 60s cooldown is no longer the
/// normal path for any refusal; it is a floor for an answer that reached the app
/// with both stripped.
protocol ServerRetryAdvising {
    var retryAfterSeconds: Int? { get }
}

enum AuthRetryAdvice {
    /// The server's wait, when the transport preserved it. `APIError.serverError`
    /// conforms to `ServerRetryAdvising` (`APIClient.swift`), and the transport
    /// fills it from the `Retry-After` header or the `retry_after` body field,
    /// whichever arrived — so every countdown below reads the real number.
    static func seconds(from error: Error) -> TimeInterval? {
        guard let advised = (error as? ServerRetryAdvising)?.retryAfterSeconds else { return nil }
        // A `retry_after` of 0 is an answer too — the cooldown has already elapsed and
        // the resend is available now. Falling back to the local minute there would
        // hide the one action that works.
        return TimeInterval(max(0, advised))
    }
}

/// The §2.5 answers the contract says must not be retried: the phone, or the passport,
/// already belongs to a different verified person; the account row is missing the
/// identifier that proves who it is; or the account itself is not active. Another
/// attempt cannot change any of them, so the step stops offering one instead of
/// burning MyID attempts on a dead end.
enum MyIDTerminalFailure: String {
    case pinflConflict
    case pinflAlreadyLinked
    case existingPinflMissing
    /// Not a MyID answer at all: MyID succeeds and the backend even mints the
    /// identity-verified token, but a non-ACTIVE `status` keeps every gated route
    /// closed (`IdentitySessionAccess.php:16-29`). Carried here because this is the
    /// switch `startMyIDSession` already consults before opening the SDK — without
    /// it the same account can start a new verification on every launch.
    case accountRestricted

    init?(code: AuthServerErrorCode?) {
        switch code {
        case .pinflConflict: self = .pinflConflict
        case .pinflAlreadyLinked: self = .pinflAlreadyLinked
        case .existingPinflMissing: self = .existingPinflMissing
        // §2.5 lists `auth.user_inactive` as terminal, and it used to fall
        // through to the generic "try again" branch: MyID completion answered
        // 403 on a blocked account, the step offered a retry, and each retry
        // spent another face scan on a status no scan can change.
        //
        // Mapped to `.accountRestricted` rather than to a sign-out, though the
        // contract's one-word action for the code is "Sign out". That word is
        // written for the sign-in path; here the session already exists and
        // §2.2 is explicit that a SUSPENDED account **can** stay signed in
        // precisely so it can retrieve its signed cash-loan evidence, which
        // §3's narrower `identity.session` gate keeps reachable. Signing that
        // user out would take away the one thing the contract deliberately
        // leaves them. `.accountRestricted` is the same refusal without that
        // cost: `startMyIDSession` already consults it, so the step stops
        // offering a scan, and the copy already says "not active" rather than
        // naming one status — honest for a check covering BLOCKED, SUSPENDED
        // and DELETED alike.
        case .userInactive: self = .accountRestricted
        default: return nil
        }
    }

    var messageKey: String {
        switch self {
        case .pinflConflict: "auth_myid_pinfl_conflict"
        case .pinflAlreadyLinked: "auth_myid_pinfl_already_linked"
        case .existingPinflMissing: "error_code_identity_pinfl_missing"
        // The existing `auth.user_inactive` sentence, reused deliberately: it is
        // already in all three `.lproj`, and it says "not active" rather than
        // "suspended", which is the honest wording for a check that also covers
        // BLOCKED and DELETED (`UserStatusEnum`).
        case .accountRestricted: "error_code_user_inactive"
        }
    }
}

struct MyIDCompleteRequest: Codable, Hashable {
    let code: String
}

struct MyIDCompletionResponse: Codable, Hashable {
    let token: String
    let user: User
    let verification: MyIDVerificationSnapshot?

    enum CodingKeys: String, CodingKey {
        case token, user, verification
    }

    /// `token` and `user` are the whole point of the call and must be strict. The
    /// verification block is read by nothing. The MyID one-time code is already spent
    /// by the time this is parsed, so a throw over an unexpected field in a block the
    /// app never displays would cost the user the entire onboarding run.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        token = try container.decode(String.self, forKey: .token)
        user = try container.decode(User.self, forKey: .user)
        verification = try? container.decodeIfPresent(MyIDVerificationSnapshot.self, forKey: .verification)
    }
}

struct MyIDVerificationSnapshot: Codable, Hashable {
    let id: String?
    let provider: String?
    let status: Int?
    let resultCode: String?
    let comparisonValue: String?
    let completedAt: String?
    let consentAt: String?
    let legal: LegalAcceptanceSnapshot?

    enum CodingKeys: String, CodingKey {
        case id, provider, status, legal
        case resultCode = "result_code"
        case comparisonValue = "comparison_value"
        case completedAt = "completed_at"
        case consentAt = "consent_at"
    }
}

// MARK: - User

/// Permission to call routes protected by the backend's `identity.verified`
/// middleware. This is deliberately separate from the richer MyID proof shown
/// in Profile: the middleware checks status, while `/me` supplies the provider,
/// PINFL and completion timestamp used for the human-facing badge.
enum IdentityAccessState: Equatable {
    case unknown
    case required
    case verified
    /// The account itself is refused, whatever its identification says. Terminal:
    /// no client-side step can lift it, so MyID must not be offered here — see
    /// `User.accountRestriction`.
    case accountRestricted
}

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let phone: String?
    let firstName: String?
    let lastName: String?
    let middleName: String?
    /// What contacts see. `first_name`/`last_name` are the MyID legal name and are
    /// immutable once verified, so this is the only identity string the user owns.
    let displayName: String?
    let role: String?
    let status: UserStatus?
    let identification: UserIdentificationSnapshot?
    let legal: UserLegalSnapshot?
    let currentPay: Int?
    let currentReceive: Int?
    let currentPayByCurrency: [String: Int]?
    let currentReceiveByCurrency: [String: Int]?
    let overallByViewCurrency: [String: Int]?
    let selectedCurrencyCode: String?
    
    enum CodingKeys: String, CodingKey {
        case id, phone, role, status
        case firstName = "first_name"
        case lastName = "last_name"
        case middleName = "middle_name"
        case displayName = "display_name"
        case identification
        case identificationStatus = "identification_status"
        case requiresIdentification = "requires_identification"
        case legal
        case currentPay = "current_pay"
        case currentReceive = "current_receive"
        case currentPayByCurrency = "current_pay_by_currency"
        case currentReceiveByCurrency = "current_receive_by_currency"
        case overallByViewCurrency = "overall_by_view_currency"
        case totalsByCurrency = "totals_by_currency"
        case balance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        middleName = try container.decodeIfPresent(String.self, forKey: .middleName)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        // Lenient: an unknown account status must cost this field, never the
        // whole /me decode — that failure logs the user out (handoff §19.1).
        status = try? container.decodeIfPresent(UserStatus.self, forKey: .status)
        if let nestedIdentification = try container.decodeIfPresent(UserIdentificationSnapshot.self, forKey: .identification) {
            identification = nestedIdentification
        } else if let flatStatus = try? container.decodeIfPresent(Int.self, forKey: .identificationStatus) {
            // The MyID-completion endpoint returns identification as a flat top-level
            // `identification_status` (+ optional `requires_identification`) rather than the
            // nested object /me uses. Reconstruct a snapshot so callers reading
            // `user.identification` off that response don't see a just-verified user as nil.
            let requires = try? container.decodeIfPresent(Bool.self, forKey: .requiresIdentification)
            identification = UserIdentificationSnapshot(
                status: flatStatus,
                provider: nil,
                pinfl: nil,
                dateOfBirth: nil,
                gender: nil,
                identifiedAt: nil,
                requiresIdentification: requires ?? nil,
                // The flat MyID-completion shape carries no expiry; the `/me`
                // refresh that follows supplies it.
                passportExpiresOn: nil
            )
        } else {
            identification = nil
        }
        legal = try container.decodeIfPresent(UserLegalSnapshot.self, forKey: .legal)
        let balanceSnapshot = try container.decodeIfPresent(BalanceSnapshot.self, forKey: .balance)

        let directCurrentPay = try container.decodeMinorUnitsIfPresent(forKey: .currentPay)
        let directCurrentReceive = try container.decodeMinorUnitsIfPresent(forKey: .currentReceive)
        let directCurrentPayByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentPayByCurrency
        )
        let directCurrentReceiveByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentReceiveByCurrency
        )
        let directOverallByViewCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .overallByViewCurrency
        )
        let overallByTotalsByCurrency = Self.decodeOverallByTotalsByCurrencyIfPresent(
            container: container,
            key: .totalsByCurrency
        )

        let selectedTotalsEntry = balanceSnapshot?.selectedTotalsByViewCurrencyEntry
        let nonMixedByCurrency = balanceSnapshot?.balancesByCurrencyMaps

        currentPay = directCurrentPay ?? selectedTotalsEntry?.pay
        currentReceive = directCurrentReceive ?? selectedTotalsEntry?.receive
        currentPayByCurrency = directCurrentPayByCurrency ?? nonMixedByCurrency?.payByCurrency
        currentReceiveByCurrency = directCurrentReceiveByCurrency ?? nonMixedByCurrency?.receiveByCurrency
        overallByViewCurrency = directOverallByViewCurrency
            ?? balanceSnapshot?.overallByViewCurrency
            ?? overallByTotalsByCurrency
        selectedCurrencyCode = balanceSnapshot?.selectedCurrencyCode
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encodeIfPresent(middleName, forKey: .middleName)
        try container.encodeIfPresent(displayName, forKey: .displayName)
        try container.encodeIfPresent(role, forKey: .role)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(identification, forKey: .identification)
        try container.encodeIfPresent(legal, forKey: .legal)
        try container.encodeMinorUnitsIfPresent(currentPay, forKey: .currentPay)
        try container.encodeMinorUnitsIfPresent(currentReceive, forKey: .currentReceive)
        try container.encodeIfPresent(currentPayByCurrency, forKey: .currentPayByCurrency)
        try container.encodeIfPresent(currentReceiveByCurrency, forKey: .currentReceiveByCurrency)
        try container.encodeIfPresent(overallByViewCurrency, forKey: .overallByViewCurrency)
    }

    private static func decodeOverallByTotalsByCurrencyIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        guard let totalsByCurrency = try? container.decode([String: TotalsByCurrencyEntry].self, forKey: key),
              !totalsByCurrency.isEmpty else {
            return nil
        }

        var overall: [String: Int] = [:]
        for (rawCode, entry) in totalsByCurrency {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            let net = entry.receive - entry.pay
            if net != 0 {
                overall[code] = net
            }
        }
        return overall.isEmpty ? nil : overall
    }

    private struct TotalsByCurrencyEntry: Decodable {
        let pay: Int
        let receive: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
        }
    }
    
    var fullName: String {
        [firstName, lastName].compactMap { $0 }.joined(separator: " ")
    }

    /// §3: show `display_name` when set, else the legal name. Every surface that names
    /// this user reads this one string, so a chosen name can never appear on one screen
    /// and the passport name on the next.
    var resolvedDisplayName: String {
        let chosen = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return chosen.isEmpty ? fullName.trimmingCharacters(in: .whitespacesAndNewlines) : chosen
    }

    /// The account-level refusal behind a non-ACTIVE `status`, or nil while the
    /// account is usable.
    ///
    /// `/me` ships the real status on both of its branches (`MeController.php:40`
    /// redacted, `:74` full), and it is the value the route gate actually reads:
    /// `IdentitySessionAccess::allowsVerifiedAccess` (`IdentitySessionAccess.php:16-29`)
    /// demands `UserStatusEnum::ACTIVE` before it looks at identification at all.
    var accountRestriction: UserStatus? {
        guard let status, status != .active else { return nil }
        return status
    }

    /// The backend route gate is status-based. Prefer its explicit
    /// `requires_identification` answer when it denies access, otherwise use the
    /// status value the middleware itself checks. A compact auth response with no
    /// identity fields is unknown, not silently unverified.
    var identityAccessState: IdentityAccessState {
        // A SUSPENDED account signs in (`VerifyPhoneOtpAction.php:88-96`) and can
        // even complete MyID and be handed an identity-verified token
        // (`CompleteMyIdVerificationAction.php:316-322`), but `allowsVerifiedAccess`
        // still refuses it, so `/me` reports `requires_identification: true`
        // forever. Reading only that flag turned the refusal into a loop: every
        // gated call 403s, each 403 reopens MyID, MyID succeeds, nothing changes —
        // while the one sentence on screen ("Verify your identity with MyID") is
        // not the reason. The status is the reason, and it is terminal here.
        if accountRestriction != nil {
            return .accountRestricted
        }
        guard let identification else { return .unknown }
        if identification.requiresIdentification == true {
            return .required
        }
        if identification.status == 2 {
            return .verified
        }
        if identification.status != nil {
            return .required
        }
        return .unknown
    }

    /// Strong proof for human-facing identity UI. A status value alone grants the
    /// same access as the backend, but must not make Profile claim the user
    /// completed MyID when provider evidence is absent.
    var hasStrongMyIDProof: Bool {
        guard let identification,
              identification.status == 2,
              identification.requiresIdentification != true,
              identification.provider?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased() == "myid",
              let pinfl = identification.pinfl?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !pinfl.isEmpty,
              let identifiedAt = identification.identifiedAt?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !identifiedAt.isEmpty else {
            return false
        }
        return true
    }

    var isMyIDVerified: Bool {
        hasStrongMyIDProof
    }

    var requiresIdentityVerification: Bool {
        identityAccessState == .required
    }

    /// A copy carrying a freshly saved `display_name`. `PUT /me/name` answers with a
    /// trimmed user — no identification, legal or balance blocks — so swapping the whole
    /// session user for that response would drop everything the rest of the app reads.
    /// Merge the single field the call actually changed instead.
    func withDisplayName(_ newValue: String?) -> User {
        User(
            id: id,
            phone: phone,
            firstName: firstName,
            lastName: lastName,
            middleName: middleName,
            displayName: newValue,
            role: role,
            status: status,
            identification: identification,
            legal: legal,
            currentPay: currentPay,
            currentReceive: currentReceive,
            currentPayByCurrency: currentPayByCurrency,
            currentReceiveByCurrency: currentReceiveByCurrency,
            overallByViewCurrency: overallByViewCurrency,
            selectedCurrencyCode: selectedCurrencyCode
        )
    }

    /// A copy whose `legal` block states no acceptance is pending.
    ///
    /// For the one caller that holds server proof the requirement is already
    /// met — the 201 from `POST /auth/myid/session` recorded the acceptance
    /// row — while the session user in hand is still the `/me` snapshot fetched
    /// at verify-otp time, BEFORE that row existed. Logging in with the stale
    /// block raises the full-window legal gate over a phone-only session, and
    /// that gate's Accept posts to a route inside `identity.verified`, so it
    /// can only 403 — with the MyID sheet the user just declined as the only
    /// exit. `current_required_documents` is informational and survives.
    func withLegalAcceptanceSatisfied() -> User {
        User(
            id: id,
            phone: phone,
            firstName: firstName,
            lastName: lastName,
            middleName: middleName,
            displayName: displayName,
            role: role,
            status: status,
            identification: identification,
            legal: UserLegalSnapshot(
                acceptanceRequired: false,
                requiredDocuments: nil,
                currentRequiredDocuments: legal?.currentRequiredDocuments
            ),
            currentPay: currentPay,
            currentReceive: currentReceive,
            currentPayByCurrency: currentPayByCurrency,
            currentReceiveByCurrency: currentReceiveByCurrency,
            overallByViewCurrency: overallByViewCurrency,
            selectedCurrencyCode: selectedCurrencyCode
        )
    }

    // For manual init if needed
    init(
        id: Int,
        phone: String?,
        firstName: String?,
        lastName: String?,
        middleName: String? = nil,
        displayName: String? = nil,
        role: String?,
        status: UserStatus?,
        identification: UserIdentificationSnapshot? = nil,
        legal: UserLegalSnapshot? = nil,
        currentPay: Int? = nil,
        currentReceive: Int? = nil,
        currentPayByCurrency: [String: Int]? = nil,
        currentReceiveByCurrency: [String: Int]? = nil,
        overallByViewCurrency: [String: Int]? = nil,
        selectedCurrencyCode: String? = nil
    ) {
        self.id = id
        self.phone = phone
        self.firstName = firstName
        self.lastName = lastName
        self.middleName = middleName
        self.displayName = displayName
        self.role = role
        self.status = status
        self.identification = identification
        self.legal = legal
        self.currentPay = currentPay
        self.currentReceive = currentReceive
        self.currentPayByCurrency = currentPayByCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.currentReceiveByCurrency = currentReceiveByCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.overallByViewCurrency = overallByViewCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(selectedCurrencyCode)
    }

    private struct BalanceSnapshot: Decodable {
        let selectedCurrencyCode: String?
        let totalsByViewCurrency: [String: ViewTotals]
        let balancesByCurrency: [BalanceByCurrencyRow]

        enum CodingKeys: String, CodingKey {
            case selectedCurrencyCode = "selected_currency_code"
            case totalsByViewCurrency = "totals_by_view_currency"
            case balancesByCurrency = "balances_by_currency"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let raw = try container.decodeIfPresent(String.self, forKey: .selectedCurrencyCode) {
                selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(raw)
            } else {
                selectedCurrencyCode = nil
            }

            totalsByViewCurrency = Self.decodeTotalsByViewCurrency(from: container, key: .totalsByViewCurrency)
            balancesByCurrency = Self.decodeBalancesByCurrency(from: container, key: .balancesByCurrency)
        }

        var selectedTotalsByViewCurrencyEntry: ViewTotals? {
            if let selectedCurrencyCode,
               let selected = totalsByViewCurrency[selectedCurrencyCode] {
                return selected
            }
            if let uzs = totalsByViewCurrency["UZS"] {
                return uzs
            }
            return totalsByViewCurrency
                .sorted { lhs, rhs in lhs.key < rhs.key }
                .first?
                .value
        }

        var overallByViewCurrency: [String: Int]? {
            var result: [String: Int] = [:]
            for (code, totals) in totalsByViewCurrency {
                if totals.balance != 0 {
                    result[code] = totals.balance
                }
            }
            return result.isEmpty ? nil : result
        }

        var balancesByCurrencyMaps: (payByCurrency: [String: Int], receiveByCurrency: [String: Int])? {
            var payByCurrency: [String: Int] = [:]
            var receiveByCurrency: [String: Int] = [:]

            for row in balancesByCurrency {
                guard let code = row.currencyCode else { continue }
                payByCurrency[code] = row.pay
                receiveByCurrency[code] = row.receive
            }

            if payByCurrency.isEmpty && receiveByCurrency.isEmpty {
                return nil
            }

            return (payByCurrency, receiveByCurrency)
        }

        private static func decodeTotalsByViewCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [String: ViewTotals] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return [:]
            }

            guard let rawMap = try? container.decode([String: ViewTotals].self, forKey: key) else {
                return [:]
            }

            var normalized: [String: ViewTotals] = [:]
            for (rawCode, totals) in rawMap {
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
                normalized[code] = totals
            }
            return normalized
        }

        private static func decodeBalancesByCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [BalanceByCurrencyRow] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return []
            }

            if let rows = try? container.decode([BalanceByCurrencyRow].self, forKey: key) {
                return rows
            }

            if let map = try? container.decode([String: ViewTotals].self, forKey: key) {
                return map.compactMap { rawCode, totals in
                    guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { return nil }
                    return BalanceByCurrencyRow(currencyCode: code, pay: totals.pay, receive: totals.receive, balance: totals.balance)
                }
            }

            return []
        }
    }

    private struct ViewTotals: Decodable {
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }
    }

    private struct BalanceByCurrencyRow: Decodable {
        let currencyCode: String?
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case currencyCode = "currency_code"
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let rawCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) {
                currencyCode = MoneyCodec.normalizedCurrencyCode(rawCode)
            } else {
                currencyCode = nil
            }
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }

        init(currencyCode: String, pay: Int, receive: Int, balance: Int) {
            self.currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode)
            self.pay = pay
            self.receive = receive
            self.balance = balance
        }
    }
}

struct UserListResponse: Codable {
    let data: [User]
    let total: Int
}

struct UserIdentificationSnapshot: Codable, Hashable {
    let status: Int?
    let provider: String?
    let pinfl: String?
    let dateOfBirth: String?
    let gender: String?
    let identifiedAt: String?
    let requiresIdentification: Bool?
    /// When the MyID passport behind this verification expires.
    ///
    /// This is a live gate, not a profile detail. The `identity.verified`
    /// middleware re-evaluates it on every request, so on the day it passes,
    /// `requires_identification` flips back to `true` and every money endpoint
    /// starts answering `403 identity.verification_required` — mid-session, on a
    /// screen that worked a minute ago.
    ///
    /// `nil` means "no known expiry", **not** expired. Treating a null as expired
    /// would lock out every account the provider gave no date for.
    let passportExpiresOn: String?

    enum CodingKeys: String, CodingKey {
        case status, provider, pinfl, gender
        case dateOfBirth = "date_of_birth"
        case identifiedAt = "identified_at"
        case requiresIdentification = "requires_identification"
        case passportExpiresOn = "passport_expires_on"
    }

    /// Spelled out so `passportExpiresOn` can default: it is absent from the flat
    /// MyID-completion shape and from every fixture that predates it, and neither
    /// of those is a caller that should have to say "no expiry" out loud.
    init(
        status: Int?,
        provider: String?,
        pinfl: String?,
        dateOfBirth: String?,
        gender: String?,
        identifiedAt: String?,
        requiresIdentification: Bool?,
        passportExpiresOn: String? = nil
    ) {
        self.status = status
        self.provider = provider
        self.pinfl = pinfl
        self.dateOfBirth = dateOfBirth
        self.gender = gender
        self.identifiedAt = identifiedAt
        self.requiresIdentification = requiresIdentification
        self.passportExpiresOn = passportExpiresOn
    }

    /// The expiry as a date, or nil when there is none to know.
    var passportExpiryDate: Date? {
        guard let passportExpiresOn else { return nil }
        return Self.dateFormatter.date(from: passportExpiresOn)
    }

    /// Already past. The gate is closed and MyID has to be run again.
    func passportHasExpired(asOf now: Date = Date()) -> Bool {
        guard let expiry = passportExpiryDate else { return false }
        return expiry < Calendar.current.startOfDay(for: now)
    }

    /// Close enough that the user should be told before the gate closes on them,
    /// rather than on the morning it does.
    func passportExpiresSoon(asOf now: Date = Date(), within days: Int = 30) -> Bool {
        guard let expiry = passportExpiryDate, !passportHasExpired(asOf: now) else { return false }
        guard let threshold = Calendar.current.date(byAdding: .day, value: days, to: now) else {
            return false
        }
        return expiry <= threshold
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

struct UserLegalSnapshot: Codable, Hashable {
    let acceptanceRequired: Bool?
    let requiredDocuments: [LegalDocument]?
    let currentRequiredDocuments: [LegalDocument]?

    enum CodingKeys: String, CodingKey {
        case acceptanceRequired = "acceptance_required"
        case requiredDocuments = "required_documents"
        case currentRequiredDocuments = "current_required_documents"
    }
}
