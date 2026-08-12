
import Foundation
import Combine
import UIKit

@MainActor
class AuthViewModel: ObservableObject {
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private var myIDCorrelationId: String?
    
    @Published var phone: String = ""
    @Published var otpCode: String = ""
    @Published var isPhoneOTPSent: Bool = false
    @Published var phoneConfirmationExpiresAt: String?
    @Published var resendAvailableAt: Date?
    @Published var myIDCode: String = ""
    @Published var myIDSessionId: String?
    @Published var myIDVerificationId: String?
    @Published var myIDSDKSession: MyIDSDKSession?
    @Published var myIDBirthDate: String = ""
    @Published var myIDPassData: String = ""
    @Published var requiredLegalDocuments: [LegalDocument] = []
    @Published var acceptedLegalTerms: Bool = false
    /// True once `POST /auth/myid/session` has answered 201 for this user — the
    /// moment the consent tick stops being a client-side boolean and becomes a
    /// `LegalAcceptance` row. `accepted_legal_documents` is validated and written
    /// by that one controller (`CreateMyIdSessionController.php:28-31,52-59,71-79`)
    /// and echoed back in `data.legal.accepted_documents`.
    ///
    /// `POST /legal/acceptances` moved off the MyID boundary in §0.0.1 and is
    /// plain phone-authenticated, so a phone-only token can write the row
    /// directly — which is exactly what `skipMyIDBeforeSession` does: step 3's
    /// Skip posts the ticked documents on the standalone route and sets this on
    /// the 2xx. So there are now TWO writers — the `myid/session` 201 and the
    /// standalone POST — and both mean the same thing: the server holds the row.
    /// Read by `canSkipMyIDForNow`.
    @Published private(set) var hasServerRecordedLegalAcceptance: Bool = false

    /// The agreement the welcome screen shows, before a phone number is typed.
    ///
    /// Deliberately a second list rather than a reuse of `requiredLegalDocuments`:
    /// this one may hold `BundledLegalTerms.document`, whose `content_hash` is a
    /// placeholder the server would refuse (`size:64`,
    /// `AcceptLegalDocumentsController.php:30`), and only the step-3 list is ever
    /// mapped into a request body. Keeping them apart is what makes the offline
    /// fallback safe to render.
    @Published private(set) var preAuthLegalDocuments: [LegalDocument] = []
    @Published private(set) var preAuthLegalSource: PreAuthLegalSource = .pending
    @Published private(set) var isLoadingPreAuthLegalDocuments: Bool = false
    /// In flight for step 3's own agreement fetch, on its own flag for the same
    /// reason the welcome gate's is: `isLoading` belongs to the auth *actions*
    /// (send code, verify, start MyID, complete MyID), and sharing it let an
    /// unrelated request in flight swallow this one — see
    /// `loadRequiredLegalDocuments`. Also what the step renders its "Loading
    /// terms…" row from, so that row now means this request and only this one.
    @Published private(set) var isLoadingLegalDocuments: Bool = false
    /// In flight for step 3's pre-session Skip — the standalone
    /// `POST /legal/acceptances`. Its own flag, not `isLoading`, so Continue does
    /// not spin for a request the user asked Skip to make; both bottom buttons
    /// disable off either flag.
    @Published private(set) var isRecordingPreSessionAcceptance: Bool = false
    /// Bumped by every reset that empties `requiredLegalDocuments`, so a fetch
    /// still in flight across a sign-out or a start-over cannot land its documents
    /// — possibly another user's — into the state that reset just cleared. The
    /// automatic retries below make that window seconds long rather than one
    /// request long, which is what makes the guard worth having.
    private var legalDocumentsLoadGeneration = 0
    /// The welcome gate's tick. Bound by `AuthWelcomeView`, which is why it is a
    /// plain `var` while everything server-derived beside it is `private(set)`.
    @Published var hasAcceptedPreAuthLegalTerms: Bool = false
    /// True when step 3's toggle arrived already on because the welcome gate had
    /// collected the same document set, so the step can say why rather than look
    /// pre-checked by the app.
    @Published private(set) var legalTermsAcceptedBeforeSignIn: Bool = false

    @Published var fullName: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// Set when the backend answered with a §2.5 code the contract forbids retrying.
    /// The step turns into a terminal explanation: offering "Try again" there only
    /// repeats a call whose answer cannot change.
    @Published private(set) var myIDTerminalFailure: MyIDTerminalFailure?
    
    /// How many times the current challenge has refused a code the user typed. The
    /// server sends no remaining-attempts counter, so this is never rendered as a
    /// number — it only decides when the rule is worth stating.
    @Published private(set) var refusedOTPAttempts: Int = 0

    @Published var currentStep: Int = 1
    @Published private(set) var navDirection: AuthNavDirection = .forward
    /// True when a signed-out verification was interrupted and there is no live
    /// OTP challenge to restore. Token-backed onboarding resumes through AppState.
    @Published private(set) var showsVerificationRestartNotice = false

    /// Non-sensitive marker: only that a verification was in flight, never any
    /// phone number, code, or document data.
    private static let verificationInProgressKey = "auth.verificationInProgress"

    /// The live SMS challenge, so a relaunch between "code sent" and "code entered"
    /// does not strand the user behind the resend cooldown with a perfectly valid
    /// code sitting in their Messages app. The code itself is never stored — only
    /// the number it went to and the two deadlines the step already renders.
    private static let pendingChallengePhoneKey = "auth.pendingChallenge.phone"
    private static let pendingChallengeExpiresAtKey = "auth.pendingChallenge.expiresAt"
    private static let pendingChallengeResendAtKey = "auth.pendingChallenge.resendAvailableAt"
    /// UserDefaults liveness flag for the Keychain-held challenge phone. The
    /// phone survives an uninstall (Keychain); this flag does not (UserDefaults)
    /// — a phone found without it belongs to a previous installation and is
    /// deleted rather than restored. Same pairing the token's install-binding
    /// uses (`TokenManager.reconcileInstallBindingLocked`).
    private static let pendingChallengeActiveKey = "auth.pendingChallenge.active"

    /// Last-resort floor for the resend cooldown, used only when a 429 arrives
    /// with neither a `Retry-After` header nor a `retry_after` body field.
    ///
    /// Since the 2026-08-06 contract every 429 carries both (§2.1), so this is no
    /// longer the normal path for any throttle — reaching it means something
    /// between the API and the app stripped them.
    private static let assumedResendCooldownSeconds: TimeInterval = 60

    /// Waits between the automatic attempts `loadRequiredLegalDocuments` makes
    /// before it gives up and shows the manual retry. Short enough that the first
    /// two land while the user is still typing a birth date, and four attempts in
    /// total cover the transient cases — a request cut off by the step transition,
    /// a network that comes back a second later, a server that 500s once — without
    /// hammering an endpoint that is genuinely down.
    private static let legalDocumentRetryDelays: [UInt64] = [
        400_000_000,
        1_500_000_000,
        4_000_000_000,
    ]

    /// When the current SMS code stops being accepted, if the API said so.
    var phoneConfirmationExpiresDate: Date? {
        DateParser.parse(phoneConfirmationExpiresAt)
    }

    /// True once the code on screen has outlived the deadline `request-otp` handed
    /// back (`RequestPhoneOtpController.php:22-27`, TTL 10 min).
    ///
    /// Worth answering locally because the server cannot: an expired code and a wrong
    /// code produce the identical 422 `auth.otp_invalid`
    /// (`VerifyPhoneOtpAction.php:61-77`, `:113-119`), so submitting after expiry was
    /// reported as "that code is incorrect" — underneath the step's own "This code has
    /// expired" notice — and counted toward the attempt warning, while the server had
    /// spent no attempt at all (`attempts` is only incremented inside the `$isUsable`
    /// branch). No known deadline is not expired.
    var isPhoneCodeExpired: Bool {
        guard let expiresAt = phoneConfirmationExpiresDate else { return false }
        return expiresAt <= Date()
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
    }

    func go(to step: Int) {
        let normalizedStep = min(max(step, 1), 6)
        guard normalizedStep != currentStep else { return }
        navDirection = (normalizedStep >= currentStep) ? .forward : .back
        currentStep = normalizedStep
    }

    func goNext() { go(to: currentStep + 1) }
    func goBack() { go(to: currentStep - 1) }

    func bootstrap(appState: AppState) {
        switch appState.sessionState {
        case let .onboarding(resumeStep, _):
            if currentStep != resumeStep {
                go(to: resumeStep)
            }
            // Nothing server-side stops a suspended account from starting another
            // verification: the session route and the completion route both accept it
            // (`CompleteMyIdVerificationAction.php:316-322`), so every relaunch that
            // lands on step 3 can spend another real face scan on a gate that is
            // reading `status`, not identification. The terminal marker is the only
            // thing `startMyIDSession` consults and it does not survive a relaunch, so
            // it is re-derived here.
            if appState.identityAccessState == .accountRestricted {
                myIDTerminalFailure = .accountRestricted
                errorMessage = MyIDTerminalFailure.accountRestricted.messageKey.localized
            }
        case .signedOut:
            // A token rejected mid-onboarding tears the session down and swaps the whole
            // tree back to the start with nothing said. `completeMyID` has already
            // cleared the relaunch marker by the time step 5 or 6 can 401, so the step
            // this view model was standing on is the only remaining evidence that this
            // was a reset rather than a first launch.
            //
            // A challenge that is still live is the one case that is NOT a restart:
            // the number comes back prefilled and the step offers "Enter code", so
            // saying "verification starts over" would contradict what is on screen.
            let restoredChallenge = Self.storedPhoneChallenge()
            showsVerificationRestartNotice = restoredChallenge == nil
                && (Self.wasVerificationInProgress() || currentStep > 1)
            Self.setVerificationInProgress(false)
            navDirection = .back
            currentStep = 1
            isLoading = false
            phone = ""
            otpCode = ""
            isPhoneOTPSent = false
            phoneConfirmationExpiresAt = nil
            myIDCode = ""
            myIDSessionId = nil
            myIDVerificationId = nil
            myIDSDKSession = nil
            myIDCorrelationId = nil
            myIDBirthDate = ""
            myIDPassData = ""
            requiredLegalDocuments = []
            legalDocumentsLoadGeneration += 1
            acceptedLegalTerms = false
            // The rows are written against a user id, but the number about to be
            // typed may be a different person's, and this flag is the client's only
            // claim that they exist. It has to be re-earned by the next
            // `myid/session`, not inherited from the session that just died.
            hasServerRecordedLegalAcceptance = false
            // The welcome gate is about to be shown again, and a gate that comes
            // back pre-ticked is not a gate. The persisted acceptance survives —
            // it is the record of what was agreed, not the state of this control.
            hasAcceptedPreAuthLegalTerms = false
            legalTermsAcceptedBeforeSignIn = false
            fullName = ""
            errorMessage = nil
            myIDTerminalFailure = nil
            refusedOTPAttempts = 0

            if let restoredChallenge {
                phone = restoredChallenge.phone
                phoneConfirmationExpiresAt = restoredChallenge.expiresAt
                resendAvailableAt = restoredChallenge.resendAvailableAt
                isPhoneOTPSent = true
            }
        case .authenticated:
            break
        }
    }

    /// A phone challenge that outlived the process, or `nil` when there is none —
    /// including when the stored one has already expired, in which case the record
    /// is dropped rather than resurrected behind a dead code.
    private static func storedPhoneChallenge(
        defaults: UserDefaults = .standard,
        now: Date = Date()
    ) -> (phone: String, expiresAt: String?, resendAvailableAt: Date?)? {
        // The number lives in the Keychain (it is PII; UserDefaults is a
        // plaintext plist), with a one-time adoption of a challenge the
        // pre-Keychain build left behind so an update mid-challenge does not
        // strand the person on a code screen for a number the app forgot.
        let migratedPhone = defaults.string(forKey: pendingChallengePhoneKey)
        if let migratedPhone {
            TokenManager.shared.savePendingChallengePhone(migratedPhone)
            // The legacy row could only have been written by THIS install, so
            // adopting it also earns the liveness flag below.
            defaults.set(true, forKey: pendingChallengeActiveKey)
            defaults.removeObject(forKey: pendingChallengePhoneKey)
        }
        // Keychain items survive an app uninstall; UserDefaults does not — the
        // same asymmetry the token's install-binding exists for. A phone whose
        // liveness flag is gone was written by a PREVIOUS installation, and
        // resurrecting it would land a fresh install on the code screen for a
        // long-expired challenge, prefilled with a number that may belong to
        // the device's previous owner. Orphans are deleted, not restored.
        guard defaults.bool(forKey: pendingChallengeActiveKey) else {
            TokenManager.shared.clearPendingChallengePhone()
            return nil
        }
        guard let storedPhone = migratedPhone ?? TokenManager.shared.getPendingChallengePhone(),
              storedPhone.count == 9 else {
            return nil
        }

        let expiresAt = defaults.string(forKey: pendingChallengeExpiresAtKey)
        if let expiresDate = DateParser.parse(expiresAt), expiresDate <= now {
            clearStoredPhoneChallenge(defaults: defaults)
            return nil
        }

        let resendAvailableAt = defaults.object(forKey: pendingChallengeResendAtKey) as? Date
        return (phone: storedPhone, expiresAt: expiresAt, resendAvailableAt: resendAvailableAt)
    }

    private static func storePhoneChallenge(
        phone: String,
        expiresAt: String?,
        resendAvailableAt: Date?,
        defaults: UserDefaults = .standard
    ) {
        TokenManager.shared.savePendingChallengePhone(phone)
        defaults.set(true, forKey: pendingChallengeActiveKey)
        // A row the pre-Keychain build may have written; never re-created.
        defaults.removeObject(forKey: pendingChallengePhoneKey)
        if let expiresAt {
            defaults.set(expiresAt, forKey: pendingChallengeExpiresAtKey)
        } else {
            defaults.removeObject(forKey: pendingChallengeExpiresAtKey)
        }
        if let resendAvailableAt {
            defaults.set(resendAvailableAt, forKey: pendingChallengeResendAtKey)
        } else {
            defaults.removeObject(forKey: pendingChallengeResendAtKey)
        }
    }

    private static func clearStoredPhoneChallenge(defaults: UserDefaults = .standard) {
        TokenManager.shared.clearPendingChallengePhone()
        defaults.removeObject(forKey: pendingChallengePhoneKey)
        defaults.removeObject(forKey: pendingChallengeActiveKey)
        defaults.removeObject(forKey: pendingChallengeExpiresAtKey)
        defaults.removeObject(forKey: pendingChallengeResendAtKey)
    }

    private static func wasVerificationInProgress(
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: verificationInProgressKey)
    }

    private static func setVerificationInProgress(
        _ value: Bool,
        defaults: UserDefaults = .standard
    ) {
        if value {
            defaults.set(true, forKey: verificationInProgressKey)
        } else {
            defaults.removeObject(forKey: verificationInProgressKey)
        }
    }

    func setOTPCode(from rawValue: String) {
        // While a challenge is live, typing means "I am fixing it", so the previous
        // refusal goes. Once the challenge is dead (§2.2 lockout drops `isPhoneOTPSent`)
        // the message is not about the digits at all — it is the only explanation the
        // step has, and wiping it on the first keystroke left a screen that answers
        // nothing and has no submit button to fail visibly instead.
        if isPhoneOTPSent {
            errorMessage = nil
        }
        otpCode = String(rawValue.filter(\.isNumber).prefix(6))
    }

    func setPhoneDigits(from rawValue: String) {
        errorMessage = nil
        let normalized = Self.normalizedPhoneDigits(from: rawValue)
        if normalized != phone {
            phoneConfirmationExpiresAt = nil
            if isPhoneOTPSent {
                otpCode = ""
                // The persisted challenge belongs to the number being abandoned;
                // restoring it on the next launch would prefill the old one.
                Self.clearStoredPhoneChallenge()
            }
            isPhoneOTPSent = false
            // The refusals belonged to the challenge this edit just abandoned.
            refusedOTPAttempts = 0
            // So did the cooldown. `RequestPhoneOtpAction.php:64-116` keys both
            // the 60-second cooldown and the hourly cap strictly on the
            // normalized phone, so a different number has an entirely separate
            // window — but this was the one field the edit never cleared, and it
            // is the field the Send button is gated on. Correcting a typo left
            // Send reading "Resend code in 47 s" for a number the server would
            // have accepted immediately, and once the hourly cap tripped on the
            // wrong number the right one was locked out for up to 59 minutes with
            // no recovery short of a force-quit.
            resendAvailableAt = nil
        }
        phone = normalized
    }

    nonisolated static func normalizedPhoneDigits(from rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        var digits = String(rawValue.filter(\.isNumber))

        if trimmed.hasPrefix("+998"), digits.hasPrefix("998") {
            digits.removeFirst(3)
        } else if digits.hasPrefix("00998") {
            digits.removeFirst(5)
        }

        while digits.count > 9 {
            if digits.hasPrefix("00998") {
                digits.removeFirst(5)
            } else if digits.hasPrefix("998") {
                digits.removeFirst(3)
            } else if digits.hasPrefix("0") {
                digits.removeFirst()
            } else {
                digits = String(digits.suffix(9))
            }
        }

        return String(digits.prefix(9))
    }

    func setMyIDCode(from rawValue: String) {
        errorMessage = nil
        myIDCode = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(128)
            .description
    }

    func setMyIDBirthDate(from rawValue: String) {
        errorMessage = nil
        myIDBirthDate = Self.confirmedMyIDBirthDate(from: rawValue) ?? ""
    }

    func setMyIDPassData(from rawValue: String) {
        errorMessage = nil
        myIDPassData = Self.normalizedPassDataInput(from: rawValue)
    }

    /// Step 5 writes `display_name`, which the server caps at 100 — see
    /// `clampedDisplayName(_:)`. Nothing stopped the field at that length, and the
    /// refusal is a bare Laravel validation 422: an `errors` map and NO `code`, so the
    /// resolver has nothing to localize off and the person is told only that the
    /// profile did not save, in front of a name they will retype identically. Capping
    /// the input takes that 422 off the table instead of explaining it after the fact.
    func setFullName(from rawValue: String) {
        errorMessage = nil
        fullName = Self.clampedDisplayName(rawValue)
    }

    /// The server's ceiling on `display_name`: `['nullable', 'string', 'max:100']` in
    /// wepay dev `app/Http/Controllers/Api/User/UpdateUserNameController.php:27`, and
    /// the column agrees — `$table->string('display_name', 100)` in
    /// `database/migrations/2026_07_26_1000_auth_security_hardening.php:15`.
    ///
    /// Both count UTF-8 code points (Laravel's `max` on a string is `mb_strlen`;
    /// `varchar(100)` is 100 characters of utf8mb4), so the budget is unicode scalars
    /// rather than Swift `Character`s — "👨‍👩‍👧" is one Character but eight scalars, and a
    /// `prefix(100)` on characters would still be refused. Whole characters are dropped
    /// so a flag or a ZWJ sequence can never truncate into a fragment.
    nonisolated static func clampedDisplayName(_ rawValue: String) -> String {
        let maximumScalars = 100
        var clamped = rawValue
        while clamped.unicodeScalars.count > maximumScalars, !clamped.isEmpty {
            clamped.removeLast()
        }
        return clamped
    }

    func setMyIDSDKError(_ message: String, code: Int? = nil, reason: String = "unknown") {
        let diagnosticProperties = myIDSDKDiagnosticProperties(reason: reason, code: code)
        // Route the details mismatch off the SDK's machine code only. The old
        // `message.contains("pasport")` arm matched prose that is already
        // localized before it reaches here, so it could only ever fire for one
        // of the three shipped languages — and never at all while the message
        // was being replaced by the resolver's generic line. `code` is carried
        // through from the SDK exception, so it is the reliable branch.
        if code == 2 {
            clearCurrentMyIDSession()
            errorMessage = "auth_myid_details_mismatch".localized
            go(to: 3)
        } else {
            errorMessage = message
        }
        Analytics.track("auth_myid_sdk_failed", properties: diagnosticProperties)
    }

    var canStartMyIDSession: Bool {
        acceptedLegalTerms && isMyIDBirthDateValid && isMyIDPassDataValid
    }

    /// Whether "Skip for now" may be offered at all.
    ///
    /// Skipping mints an `.authenticated` session on the phone-only token, and the
    /// first `/me` after it is read for `legal.acceptance_required`
    /// (`GetUserLegalStatusAction.php:34-41`). With no acceptance row written the
    /// answer is `true` with a non-empty `required_documents`, so
    /// `AppState.requiresLegalAcceptance` flips and `LegalReacceptanceView` covers
    /// the whole window (`QarzQursApp.swift:293`). Since wepay `94a45d0` its
    /// Accept actually works on a phone-only token (`/legal/acceptances` moved to
    /// plain `auth:sanctum`), so this is no longer the hard 403 wall it was —
    /// but a skip whose very first screen is a terms gate over an agreement the
    /// person was never shown during sign-up is still the wrong front door.
    /// So the skip must not exist before the row does.
    ///
    /// Second arm: a deployment that publishes no agreement at all.
    /// `loadRequiredLegalDocuments` sets `acceptedLegalTerms` against an empty
    /// document list only for `acceptance_required == false`, and `/me` computes its
    /// answer from the same `ListRequiredLegalDocumentsAction` — so there is no row
    /// that could be missing and no gate that can be raised.
    var canSkipMyIDForNow: Bool {
        hasServerRecordedLegalAcceptance || (requiredLegalDocuments.isEmpty && acceptedLegalTerms)
    }

    /// Whether step 3 may offer its pre-session Skip. Wider than
    /// `canSkipMyIDForNow` by exactly one state: documents are on screen and
    /// ticked but no server row exists yet — `skipMyIDBeforeSession` writes the
    /// row itself before handing over, so the tick is enough here. The
    /// failed-fetch state (empty list, tick off) still refuses: there is nothing
    /// to post and nothing to vouch that consent was ever shown.
    var canSkipMyIDBeforeSession: Bool {
        canSkipMyIDForNow || (acceptedLegalTerms && !requiredLegalDocuments.isEmpty)
    }

    var canRequestOTP: Bool {
        phone.count == 9
    }

    var canVerifyOTP: Bool {
        isPhoneOTPSent && phone.count == 9 && otpCode.count == 6
    }

    /// §2.2: after a fixed number of wrong codes the backend burns the challenge and
    /// then refuses even the correct code. Until it fired, nothing on the step implied
    /// the retries were counted — `error_code_otp_invalid` ("Check it and try again")
    /// reads as unlimited — so the first the user heard of the limit was the
    /// post-mortem. The warning states the rule while a code that still works is on
    /// screen, and it names no number: the limit belongs to the server, which sends no
    /// counter, so a hardcoded "5" here would go stale without anyone noticing. One
    /// refusal is a typo; a second is the point where the rule becomes worth saying.
    var showsOTPAttemptLimitWarning: Bool {
        isPhoneOTPSent && refusedOTPAttempts >= 2
    }

    var formattedPhone: String {
        Self.formattedPhoneDigits(phone)
    }

    nonisolated static func formattedPhoneDigits(_ rawValue: String) -> String {
        let digits = Array(String(rawValue.filter(\.isNumber).prefix(9)))
        var formatted = ""

        for (index, digit) in digits.enumerated() {
            if index == 2 || index == 5 || index == 7 {
                formatted.append(" ")
            }
            formatted.append(digit)
        }

        return formatted
    }

    nonisolated static func formattedBirthDateInput(from rawValue: String) -> String {
        let digits = birthDateInputDigits(from: rawValue)
        guard !digits.isEmpty else { return "" }

        var result = ""
        for (index, digit) in digits.enumerated() {
            if index == 2 || index == 4 {
                result.append(".")
            }
            result.append(digit)
        }
        return result
    }

    nonisolated static func birthDateInputDigits(from rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let isoParts = trimmed.split(separator: "-", omittingEmptySubsequences: false)

        if isoParts.count == 3,
           isoParts[0].count == 4,
           isoParts[1].count == 2,
           isoParts[2].count == 2,
           isoParts.allSatisfy({ asciiDigits(from: String($0), limit: $0.count) == String($0) }) {
            return String(isoParts[2] + isoParts[1] + isoParts[0])
        }

        return asciiDigits(from: trimmed, limit: 8)
    }

    nonisolated static func confirmedMyIDBirthDate(
        from rawValue: String,
        relativeTo referenceDate: Date = Date(),
        timeZone: TimeZone = .current
    ) -> String? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let isoParts = trimmed.split(separator: "-", omittingEmptySubsequences: false)

        let year: Int
        let month: Int
        let day: Int

        if isoParts.count == 3,
           isoParts[0].count == 4,
           isoParts[1].count == 2,
           isoParts[2].count == 2,
           isoParts.allSatisfy({ asciiDigits(from: String($0), limit: $0.count) == String($0) }),
           let parsedYear = Int(isoParts[0]),
           let parsedMonth = Int(isoParts[1]),
           let parsedDay = Int(isoParts[2]) {
            year = parsedYear
            month = parsedMonth
            day = parsedDay
        } else {
            let digits = asciiDigits(from: trimmed, limit: 8)
            guard digits.count == 8 else { return nil }
            let dayEnd = digits.index(digits.startIndex, offsetBy: 2)
            let monthEnd = digits.index(dayEnd, offsetBy: 2)
            guard let parsedDay = Int(digits[..<dayEnd]),
                  let parsedMonth = Int(digits[dayEnd..<monthEnd]),
                  let parsedYear = Int(digits[monthEnd...]) else {
                return nil
            }
            year = parsedYear
            month = parsedMonth
            day = parsedDay
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = timeZone
        let components = DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day
        )
        guard let date = calendar.date(from: components) else { return nil }

        let confirmed = calendar.dateComponents([.year, .month, .day], from: date)
        guard confirmed.year == year,
              confirmed.month == month,
              confirmed.day == day,
              date <= calendar.startOfDay(for: referenceDate) else {
            return nil
        }

        return String(
            format: "%04d-%02d-%02d",
            locale: Locale(identifier: "en_US_POSIX"),
            year,
            month,
            day
        )
    }

    nonisolated static func normalizedPassDataInput(from rawValue: String) -> String {
        var prefix = ""
        var numberSuffix = ""

        for scalar in rawValue.unicodeScalars {
            if prefix.count < 2 {
                if (65...90).contains(scalar.value) {
                    prefix.append(Character(String(scalar)))
                } else if (97...122).contains(scalar.value) {
                    let uppercasedScalar = UnicodeScalar(scalar.value - 32)!
                    prefix.append(Character(String(uppercasedScalar)))
                }
            } else if (48...57).contains(scalar.value) {
                numberSuffix.append(Character(String(scalar)))
            }

            if prefix.count == 2, numberSuffix.count == 7 {
                break
            }
        }

        return prefix + numberSuffix
    }

    nonisolated static func isValidMyIDBirthDate(_ value: String) -> Bool {
        confirmedMyIDBirthDate(from: value) != nil
    }

    nonisolated static func isValidMyIDPassData(_ value: String) -> Bool {
        let normalized = normalizedPassDataInput(from: value)
        return normalized.range(of: "^[A-Z]{2}[0-9]{7}$", options: .regularExpression) != nil
    }

    private nonisolated static func asciiDigits(from rawValue: String, limit: Int) -> String {
        var result = ""
        for scalar in rawValue.unicodeScalars where (48...57).contains(scalar.value) {
            result.append(Character(String(scalar)))
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - API Calls

    func requestOTP() async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        guard let fullPhoneNumber else {
            errorMessage = "auth_enter_valid_phone".localized
            return
        }

        isLoading = true
        errorMessage = nil
        showsVerificationRestartNotice = false

        do {
            let response: APIResponse<OTPRequestPayload> = try await apiClient.request(
                .requestOTP,
                method: "POST",
                body: OTPRequest(phone: fullPhoneNumber)
            )
            isPhoneOTPSent = true
            phoneConfirmationExpiresAt = response.data.expiresAt
            otpCode = ""
            // A fresh code is a fresh allowance; the previous challenge's refusals
            // must not carry the warning over onto it.
            refusedOTPAttempts = 0
            isLoading = false
            // Users double-tap resend when SMS is slow; a visible cooldown
            // sets the expectation the backend already enforces.
            resendAvailableAt = Date().addingTimeInterval(Self.assumedResendCooldownSeconds)
            // The code is valid for ten minutes and the resend is locked for one, so a
            // relaunch in between must land back on this challenge rather than on a
            // blank field whose only control is refused. Nothing secret is written:
            // the number and the two deadlines the step already shows.
            Self.storePhoneChallenge(
                phone: phone,
                expiresAt: phoneConfirmationExpiresAt,
                resendAvailableAt: resendAvailableAt
            )
            // The rest of the flow cannot be resumed after a relaunch; remember that an
            // attempt was under way so the restart can be explained.
            Self.setVerificationInProgress(true)
            Analytics.track("auth_otp_requested")
            if originatingStep == 1, currentStep == originatingStep {
                go(to: 2)
            }
        } catch {
            isLoading = false
            // Every 429 states its own wait now. Handoff §2.1: "Every 429 in the
            // API now carries `Retry-After` and a `retry_after` body field,
            // including `auth.rate_limited` and `moderation.report_rate_limited`.
            // Both of those limiters previously dropped the header, which is why
            // the client had to assume a 60-second cooldown. Stop guessing — read
            // the value." So all four OTP throttles — the two domain ones
            // (`auth.otp_resend_cooldown`, `auth.otp_resend_limit`) and the per-IP
            // `auth.rate_limited` — come through here.
            if let advisedWait = AuthRetryAdvice.seconds(from: error) {
                resendAvailableAt = Date().addingTimeInterval(advisedWait)
            } else if Self.serverStatus(from: error) == 429 {
                // A 429 carrying neither the header nor the body field means both
                // were lost in transit — a proxy or CDN, not the API. Kept as a
                // floor rather than deleted: with no advice at all, nothing winds
                // the clock, and the CTA sits enabled through a refusal that lasts
                // up to a minute, inviting the identical 429 on every tap. §2.1 is
                // also explicit that a 429 must never be auto-retried and must
                // always render a countdown, so guessing beats showing a live
                // button that cannot work.
                resendAvailableAt = Date().addingTimeInterval(Self.assumedResendCooldownSeconds)
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            Analytics.track("auth_otp_request_failed")
        }
    }

    func verifyOTP(appState: AppState) async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        guard let fullPhoneNumber else {
            errorMessage = "auth_enter_valid_phone".localized
            return
        }

        let code = otpCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.count == 6 else {
            errorMessage = "auth_enter_six_digit_code".localized
            return
        }

        // Sending an expired code buys a 422 that is indistinguishable from a wrong
        // one, so the step would contradict itself: "That code is incorrect" over the
        // notice already reading "This code has expired". The deadline is known here —
        // answer it rather than ask.
        guard !isPhoneCodeExpired else {
            errorMessage = "auth_code_expired".localized
            AppHaptics.error()
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let response: OTPVerificationPayload = try await apiClient.request(
                .verifyOTP,
                method: "POST",
                body: OTPVerificationRequest(phone: fullPhoneNumber, code: code)
            )
            // The server has consumed this challenge once it returns 200, even if
            // secure storage or the following /me refresh fails locally.
            Self.clearStoredPhoneChallenge()
            Self.setVerificationInProgress(false)

            guard appState.beginOnboardingSession(
                token: response.token,
                user: response.user,
                resumeStep: 3
            ) else {
                isLoading = false
                errorMessage = "auth_secure_storage_failed".localized
                return
            }

            let refreshedUser = await appState.refreshCurrentUser() ?? response.user
            guard appState.sessionState.isLoggedIn else {
                isLoading = false
                errorMessage = "auth_token_missing_verify_again".localized
                return
            }

            // The OTP was accepted, but the account behind it may still be refused
            // everywhere else: `VerifyPhoneOtpAction.php:88-96` deliberately lets
            // SUSPENDED sign in, while `IdentitySessionAccess.php:16-29` denies it
            // verified access whatever MyID says.
            let isAccountRestricted = refreshedUser.identityAccessState == .accountRestricted

            if refreshedUser.identityAccessState == .verified {
                guard appState.login(token: response.token, user: refreshedUser) else {
                    isLoading = false
                    errorMessage = "auth_secure_storage_failed".localized
                    return
                }
            } else {
                appState.updateSessionUser(refreshedUser)
                appState.markOnboardingStep(3)
            }
            if let verifiedPhone = response.user.phone {
                phone = String(verifiedPhone.filter(\.isNumber).suffix(9))
            }
            isLoading = false
            isPhoneOTPSent = false
            phoneConfirmationExpiresAt = nil
            refusedOTPAttempts = 0
            // The step auto-submits on the sixth digit and only buzzed on
            // failure; confirm the accepted code with a matching success tap.
            if isAccountRestricted {
                AppHaptics.error()
            } else {
                AppHaptics.success()
            }
            Analytics.track("auth_otp_verified")

            if isAccountRestricted {
                // The marker, not the step, is what breaks the loop: step 3 is where
                // this account lands either way (`beginOnboardingSession` above pinned
                // the resume step at 3, and `normalizedOnboardingResumeStep` has
                // nothing below it), and `startMyIDSession` refuses while this is set.
                // Holding the user on step 2 instead would leave a live Verify button
                // over a spent challenge, whose 422 would replace this line with
                // "That code is incorrect".
                myIDTerminalFailure = .accountRestricted
                errorMessage = MyIDTerminalFailure.accountRestricted.messageKey.localized
            }

            if refreshedUser.identityAccessState != .verified,
               originatingStep == 2,
               currentStep == originatingStep {
                go(to: 3)
            }
        } catch {
            isLoading = false
            let failureCode = AuthServerErrorCode(error: error)
            if failureCode == .otpAttemptsExceeded {
                // After 5 wrong codes the challenge is burned and even the correct code
                // is refused (§2.2). Drop the sent state so the step stops auto-firing
                // the sixth digit into a dead challenge, and hand the countdown the
                // server's own `retry_after`: the local clock is only wound on a
                // successful send, so resend — the one action that still works — would
                // otherwise sit behind a stale or missing timer.
                isPhoneOTPSent = false
                phoneConfirmationExpiresAt = nil
                // These digits belong to a challenge that no longer exists, so this
                // is the one refusal where clearing the row is the honest move.
                otpCode = ""
                Self.clearStoredPhoneChallenge()
                resendAvailableAt = Date().addingTimeInterval(
                    AuthRetryAdvice.seconds(from: error) ?? Self.assumedResendCooldownSeconds
                )
                // The challenge is gone, so the "this code will stop working" warning
                // has nothing left to warn about — the exhausted line replaces it.
                refusedOTPAttempts = 0
                errorMessage = "auth_otp_attempts_exhausted".localized
            } else {
                // The digits are kept. Wiping all six on every refusal — a wrong
                // code, a dropped connection, a 500 — made a one-character typo a
                // full retype off the Messages app, on a step whose only submit is
                // the automatic one that fires on the sixth digit.
                //
                // Only a code the server actually rejected counts. A dropped
                // connection or a 500 spends no attempt, and treating it as one would
                // warn about a limit the user is nowhere near. Nor does a challenge
                // that expired while this request was in flight: the server answers
                // that with the same `auth.otp_invalid`, but leaves `attempts`
                // untouched (`VerifyPhoneOtpAction.php:61-77`).
                if Self.serverErrorCode(from: error) == Self.invalidOTPCode,
                   !isPhoneCodeExpired {
                    refusedOTPAttempts += 1
                }
                // The per-IP limiter states its wait like every other 429 (§2.1);
                // the `??` is the same lost-in-transit floor `requestOTP` keeps.
                if Self.serverStatus(from: error) == 429 {
                    resendAvailableAt = Date().addingTimeInterval(
                        AuthRetryAdvice.seconds(from: error) ?? Self.assumedResendCooldownSeconds
                    )
                }
                errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            }
            AppHaptics.error()
            Analytics.track(
                "auth_otp_verify_failed",
                properties: ["failure_code": failureCode?.rawValue ?? "unmapped"]
            )
        }
    }

    /// Step 3's agreement fetch, with its own recovery.
    ///
    /// Every route into this used to end in the same dead screen: one attempt, and
    /// on anything other than a 200 the step sat on "No required legal documents
    /// are available" until the user found the Try Again link — which is the only
    /// control that could revive it, because the consent toggle is inert without a
    /// document set and Continue is inert without the tick. A dropped packet on the
    /// way into the step, a server hiccup, or the request being cancelled as the
    /// view was replaced all produced a screen that looked like a permanent policy
    /// answer ("there is nothing to accept, come back later") rather than the
    /// transient failure it was. So the retry the user was performing by hand is
    /// done here instead, and the manual link stays as the last resort.
    func loadRequiredLegalDocuments() async {
        // Deliberately NOT `isLoading`. That flag is shared with `verifyOTP`,
        // `startMyIDSession` and `completeMyID`, so any of them in flight silently
        // turned this into a no-op — including a Try Again tap, which is how the
        // one escape hatch could itself do nothing. An in-flight guard should
        // guard this request, and nothing else.
        guard !isLoadingLegalDocuments, requiredLegalDocuments.isEmpty else { return }

        let generation = legalDocumentsLoadGeneration
        isLoadingLegalDocuments = true
        defer { isLoadingLegalDocuments = false }
        // Step 3 runs this from `.task`, so it is the first thing that touches
        // `errorMessage` after any navigation onto the step. A terminal §2.5 answer
        // is not a stale line a background load may clear: nothing on this step can
        // lift it, and clearing it would leave a restricted account filling in a
        // passport form with no reason on screen for the refusal waiting at Continue.
        if myIDTerminalFailure == nil {
            errorMessage = nil
        }

        for attempt in 0...Self.legalDocumentRetryDelays.count {
            do {
                let response: APIResponse<LegalRequiredPayload> = try await apiClient.request(.legalRequired(context: "auth"))
                guard generation == legalDocumentsLoadGeneration else { return }
                // An authenticated Profile or resumed-onboarding user may already have
                // accepted the active app terms, so `required_documents` is empty. MyID
                // still records fresh consent against this verification; the backend
                // supplies the complete agreement in `current_required_documents`.
                // That preference is one rule with three call sites, so it is read off
                // `ProfileLegalSupport` rather than re-spelled here.
                let documents = ProfileLegalSupport.documents(from: response.data)
                requiredLegalDocuments = documents
                acceptedLegalTerms = response.data.acceptanceRequired == false && documents.isEmpty
                redeemPreAuthLegalAcceptance(against: documents)
                return
            } catch {
                // A cancelled load is not a failed one. `.task` is cancelled every
                // time the step is replaced — by the slide to step 4, by the flow
                // being torn down — and painting that as "the terms could not be
                // loaded" is both untrue and unfixable from where the user is
                // standing. The next appearance runs this again from scratch.
                if Task.isCancelled { return }
                guard generation == legalDocumentsLoadGeneration else { return }

                guard attempt < Self.legalDocumentRetryDelays.count else {
                    errorMessage = ErrorMessageResolver.visibleMessage(for: error)
                    Analytics.track("auth_legal_documents_load_failed")
                    return
                }

                try? await Task.sleep(nanoseconds: Self.legalDocumentRetryDelays[attempt])
                if Task.isCancelled { return }
                guard generation == legalDocumentsLoadGeneration else { return }
            }
        }
    }

    // MARK: - Pre-authentication legal gate

    /// Loads the agreement for the welcome screen, unauthenticated.
    ///
    /// `GET /legal/required` is registered outside `auth:sanctum`
    /// (`routes/api.php:20-21`) and resolves any bearer by hand while staying
    /// usable without one (`ListRequiredLegalDocumentsController.php:33-53`), so a
    /// signed-out call is legal and answers with `required_documents` and no
    /// `current_required_documents`. `APIClient` attaches no `Authorization`
    /// without a token, and its 401 handler only tears a session down when the
    /// request carried one — a token-less call here cannot log anybody out.
    ///
    /// Runs on its own `isLoadingPreAuthLegalDocuments` rather than on `isLoading`:
    /// `isLoading` gates the Send Code button on step 1 and the Continue button on
    /// step 3, and a welcome-screen fetch has no business disabling either.
    func loadPreAuthLegalDocuments() async {
        guard !isLoadingPreAuthLegalDocuments else { return }
        // Only a server answer is final. A bundled list is re-tried on the next
        // appearance, because the network that failed may since have come back.
        guard preAuthLegalSource != .server else { return }

        isLoadingPreAuthLegalDocuments = true

        do {
            let response: APIResponse<LegalRequiredPayload> = try await apiClient.request(
                .legalRequired(context: "auth")
            )
            let documents = ProfileLegalSupport.documents(from: response.data)
            if documents.isEmpty {
                // `acceptance_required` is literally "the required list is not
                // empty" on this branch (`ListRequiredLegalDocumentsController.php:47`),
                // and `config/legal.php:6-12` always requires one document in the
                // `auth` context — so an empty answer is a misconfiguration, not
                // permission to skip the gate.
                applyBundledLegalTerms()
            } else {
                applyPreAuthLegalDocuments(documents, source: .server)
            }
        } catch {
            // Deliberately no error line and no retry button. The gate's job is to
            // present the agreement, and a reviewer on a bad hotel network who gets
            // past it without seeing one is an automatic re-rejection under 1.2 —
            // so the offline copy is shown and the tick is still demanded.
            applyBundledLegalTerms()
            Analytics.track("auth_pre_auth_legal_fallback")
        }

        isLoadingPreAuthLegalDocuments = false
    }

    private func applyBundledLegalTerms() {
        applyPreAuthLegalDocuments([BundledLegalTerms.document], source: .bundled)
    }

    private func applyPreAuthLegalDocuments(
        _ documents: [LegalDocument],
        source: PreAuthLegalSource
    ) {
        // A bundled list is retried on the next appearance, so the text on screen
        // can be replaced while a tick is already standing — and a tick that
        // survives the swap would have the user agreeing to a document they were
        // never shown. `LegalDocument.id` is code + version + hash, so it changes
        // on exactly the substitutions that matter.
        if documents.map(\.id) != preAuthLegalDocuments.map(\.id) {
            hasAcceptedPreAuthLegalTerms = false
        }
        preAuthLegalDocuments = documents
        preAuthLegalSource = source
    }

    /// Records the welcome tick so it outlives the SMS round trip.
    ///
    /// Called as the welcome CTA hands off to step 1, not on every toggle: the
    /// stored record is evidence of an agreement, and writing one for a box that
    /// is being ticked and unticked would make it evidence of nothing.
    func confirmPreAuthLegalAcceptance() {
        guard hasAcceptedPreAuthLegalTerms, !preAuthLegalDocuments.isEmpty else { return }
        PreAuthLegalAcceptanceStore.save(
            preAuthLegalDocuments.map { PreAuthLegalAcceptance(document: $0) }
        )
        Analytics.track(
            "auth_pre_auth_legal_accepted",
            properties: ["source": preAuthLegalSource.rawValue]
        )
    }

    /// Carries the welcome tick onto step 3, where a token finally exists.
    ///
    /// The acceptance itself is recorded by `POST /auth/myid/session`, which takes
    /// `accepted_legal_documents` with a phone-only bearer
    /// (`CreateMyIdSessionController.php:26-29`) — `POST /legal/acceptances` cannot
    /// be used here at all, since it sits inside the `identity.verified` group
    /// (`routes/api.php:79-81`) and that token does not exist until MyID has
    /// already finished. So the redemption is exactly this: turn the step's toggle
    /// on, and let `startMyIDSession` post the SERVER's own documents. The stored
    /// hashes are never sent; they only decide whether the earlier tick still
    /// stands for what is now on screen.
    private func redeemPreAuthLegalAcceptance(against documents: [LegalDocument]) {
        guard !documents.isEmpty else {
            legalTermsAcceptedBeforeSignIn = false
            return
        }

        let stored = PreAuthLegalAcceptanceStore.load()
        guard !stored.isEmpty else {
            legalTermsAcceptedBeforeSignIn = false
            return
        }

        // Every required document has to be covered. A partial match means the
        // server is asking for something the welcome screen never showed, and a
        // tick the user never made cannot be inferred from one they did.
        let isFullyCovered = documents.allSatisfy { document in
            stored.contains { $0.vouchesFor(document) }
        }

        legalTermsAcceptedBeforeSignIn = isFullyCovered
        guard isFullyCovered else { return }
        acceptedLegalTerms = true
    }

    /// Leaves identity for later and drops the person into the app on the
    /// phone-only token `verify-otp` already minted.
    ///
    /// This existed before, was removed in `78befcf`, and is back because the
    /// reason it went is only half true now. The commit's note — "MyID completion
    /// is the only thing that mints a bearer" — was never right about the token
    /// (`verify-otp` mints one, handoff §2.2); what it was right about is where
    /// the old version went. It jumped to **step 5**, and both remaining steps
    /// call routes inside the server's `identity.verified` group — `PUT /me/name`
    /// and `/contacts/sync` — so skipping produced two screens that could only
    /// 403. This one skips those steps entirely and completes onboarding instead.
    ///
    /// What the person gets is a real read-tier session. Since the read-tier
    /// ungate (wepay `origin/dev` ≥ `f7f1a1e`; spec §2.2) a phone-only token is
    /// served every read except `/users` search and `/contacts*` — Home, Chats
    /// and Activity all render — and every money WRITE raises the identity gate
    /// that `performAfterIdentityVerification` already owns. That is the honest
    /// shape of "later", not a degraded one: the alternative was a wall.
    ///
    /// **App Review note.** The guideline 1.2 safety controls sit lower still:
    /// since wepay `94a45d0` `/reports/reasons`, `POST /reports`, the three
    /// `/me/blocks` routes and `POST /legal/acceptances` are on plain
    /// `auth:sanctum` — deliberately the least gated routes in the API — so a
    /// skipped session can report, block and accept terms, and the read tier
    /// above is what gives it content to exercise them on. Which is why the
    /// demo-account notes in the Apple reply now tell the reviewer TO tap
    /// "Skip for now" (`AppStore/Submission.md`): a reviewer cannot pass real
    /// MyID anyway — it wants an Uzbek passport and a liveness scan.
    ///
    /// Step 3's Skip: records the consent tick as a real `LegalAcceptance` row
    /// FIRST — the standalone `POST /legal/acceptances` is plain
    /// `auth:sanctum` since wepay `94a45d0`, so the phone-only token in hand can
    /// write it — and only then hands over to `skipMyIDForNow`. The order is the
    /// whole design: the row must exist before the session does, or the first
    /// screen of the skipped session is a legal gate (the old ONB-4 dead end).
    ///
    /// On failure nothing moves: the error renders inline on step 3 and the
    /// person still holds a working flow (Continue, retry, or start over).
    /// A resumed onboarding whose earlier launch already got a `myid/session`
    /// 201 re-posts the same documents — the acceptance route tolerates
    /// re-acceptance (it is the same call the in-app legal gate repeats), so the
    /// worst case is a duplicate row vouching for the same consent.
    ///
    /// The no-documents deployment (`canSkipMyIDForNow`'s second arm) posts
    /// nothing: there is no row the session could be missing.
    func skipMyIDBeforeSession(appState: AppState) async {
        guard case .onboarding = appState.sessionState else { return }
        guard !isRecordingPreSessionAcceptance, !isLoading else { return }

        // Already safe to skip — the server holds the row, or published no
        // agreement at all. Nothing to post.
        if canSkipMyIDForNow {
            skipMyIDForNow(appState: appState)
            return
        }

        // The terms fetch failed and left nothing postable, so Skip used to be
        // hidden outright — and with Continue disabled for the same reason, the
        // only remaining move on a passport-and-date-of-birth form was to start
        // over into the same wall. A person's way out of an identity form must
        // not depend on a network call succeeding. Fetch once more from here:
        // it either succeeds and the ordinary path below runs, or it fails and
        // says so on the step. What it never does is leave the form unexitable.
        //
        // Safe to call directly: the loader no-ops unless the list is empty, and
        // it redeems the welcome screen's tick against whatever it fetches.
        if !canSkipMyIDForNow, requiredLegalDocuments.isEmpty {
            isRecordingPreSessionAcceptance = true
            await loadRequiredLegalDocuments()
            isRecordingPreSessionAcceptance = false
            guard case .onboarding = appState.sessionState, currentStep == 3 else { return }
            if canSkipMyIDForNow {
                skipMyIDForNow(appState: appState)
                return
            }
        }

        // The remaining eligible state: server-fetched documents on screen with
        // the tick on. Only that list is postable — the bundled offline copy's
        // placeholder hash would be refused (`size:64`) and deliberately never
        // maps into a request body.
        guard acceptedLegalTerms, !requiredLegalDocuments.isEmpty else {
            // Reachable only when the retry above fetched documents the tick
            // does not cover. Silence here is what would make the button look
            // broken; name the one thing that is missing instead.
            errorMessage = requiredLegalDocuments.isEmpty
                ? "auth_terms_not_loaded".localized
                : "auth_accept_required_terms".localized
            return
        }

        isRecordingPreSessionAcceptance = true
        errorMessage = nil
        defer { isRecordingPreSessionAcceptance = false }

        do {
            let request = LegalAcceptanceRequest(
                acceptedLegalDocuments: requiredLegalDocuments.map(\.acceptedRequest)
            )
            try await apiClient.requestVoid(.legalAcceptances, method: "POST", body: request)
        } catch {
            // Inline on step 3, never a fall-through into a session that would
            // greet the user with the gate this POST exists to prevent.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return
        }

        // Still the same onboarding, after the await. The back chevron and the
        // start-over dialog stay live during the POST (only the Skip button
        // disables), so a user who backed out mid-request must not be logged
        // into the session they just abandoned.
        guard case .onboarding = appState.sessionState, currentStep == 3 else { return }

        // The row exists; the on-device pre-auth tick has done its job (same
        // cleanup the `myid/session` 201 performs, for the same reason).
        PreAuthLegalAcceptanceStore.clear()
        legalTermsAcceptedBeforeSignIn = false
        hasServerRecordedLegalAcceptance = true
        Analytics.track("auth_legal_accepted_pre_session")
        skipMyIDForNow(appState: appState)
    }

    func skipMyIDForNow(appState: AppState) {
        guard case .onboarding = appState.sessionState else { return }
        // The load-bearing precondition, not a formality: skipping before the
        // acceptance row exists lands an authenticated session whose only visible
        // control is a terms gate that 403s forever. `canSkipMyIDForNow` carries the
        // whole argument. Both call sites already hide the button in that state, so
        // this is the invariant restated where it is enforced rather than a branch
        // the UI can reach.
        guard canSkipMyIDForNow else { return }
        guard let token = tokenStore.getToken(), !token.isEmpty else {
            // No token means `verify-otp` never landed, so there is nothing to
            // carry into the app. Starting from the number is the only exit.
            errorMessage = "auth_token_missing_verify_again".localized
            return
        }

        errorMessage = nil
        myIDTerminalFailure = nil
        clearSensitiveMyIDState()
        requiredLegalDocuments = []
        acceptedLegalTerms = false
        Self.setVerificationInProgress(false)

        guard let user = appState.currentUser else {
            errorMessage = "auth_token_missing_verify_again".localized
            return
        }
        // The snapshot in hand was fetched at verify-otp time, BEFORE
        // `POST /auth/myid/session` wrote the acceptance row, so on a first-time
        // account its `legal` block still demands documents. Logging in with it
        // verbatim raises the full-window legal gate — whose Accept posts to a
        // route inside `identity.verified` and can only 403 on this phone-only
        // token, re-raising the MyID sheet the user just declined. When the
        // server has recorded the acceptance (`hasServerRecordedLegalAcceptance`
        // is that proof, and the guard above requires it unless the server said
        // no documents were needed at all), the block is stale, not true —
        // nothing refreshes `/me` first, because `login` stamps
        // `lastMeRefreshAt` and throttles the fetch Home would otherwise fire.
        let sessionUser = hasServerRecordedLegalAcceptance
            ? user.withLegalAcceptanceSatisfied()
            : user
        guard appState.login(token: token, user: sessionUser) else {
            errorMessage = "auth_secure_storage_failed".localized
            return
        }
        // The contacts step is one of the two being skipped, so record that it
        // did not run — otherwise the reminder never fires for these users.
        appState.setContactsSyncStatus(synced: false)
        Analytics.track("auth_myid_skipped")
    }

    func startMyIDSession() async {
        guard !isLoading else { return }
        // The §2.5 refusals are terminal — this PINFL belongs to somebody else —
        // so a fresh session only walks the user back to the same wall.
        if let terminalFailure = myIDTerminalFailure {
            errorMessage = terminalFailure.messageKey.localized
            return
        }
        let originatingStep = currentStep

        if requiredLegalDocuments.isEmpty {
            // Held across the pre-flight fetch so Continue keeps showing its
            // spinner through it. The fetch used to raise `isLoading` itself; now
            // that it runs on its own flag, a tap that lands on an empty document
            // set would otherwise sit there looking ignored — and it can now wait
            // through several retries rather than one request.
            isLoading = true
            await loadRequiredLegalDocuments()
            isLoading = false
        }

        guard acceptedLegalTerms else {
            errorMessage = "auth_accept_required_terms".localized
            return
        }

        guard let confirmedBirthDate = Self.confirmedMyIDBirthDate(from: myIDBirthDate) else {
            errorMessage = "auth_birth_date_format_error".localized
            return
        }
        myIDBirthDate = confirmedBirthDate

        let normalizedPassData = Self.normalizedPassDataInput(from: myIDPassData)
        guard isMyIDPassDataValid else {
            errorMessage = "auth_passport_format_error".localized
            return
        }
        myIDPassData = normalizedPassData

        let acceptedDocuments = requiredLegalDocuments.map(\.acceptedRequest)
        guard !acceptedDocuments.isEmpty || requiredLegalDocuments.isEmpty else {
            errorMessage = "auth_terms_not_loaded".localized
            return
        }

        isLoading = true
        errorMessage = nil
        myIDTerminalFailure = nil

        do {
            let request = MyIDSessionRequest(
                acceptedLegalDocuments: acceptedDocuments,
                birthDate: confirmedBirthDate,
                deviceId: currentDeviceId(),
                appVersion: currentAppVersion(),
                locale: currentLocaleCode(),
                isResident: true,
                passData: normalizedPassData
            )
            let response: APIResponse<MyIDSessionPayload> = try await apiClient.request(
                .myIDSession,
                method: "POST",
                body: request
            )
            myIDCorrelationId = response.data.correlationId
            myIDVerificationId = response.data.verificationId
            myIDSessionId = response.data.sdk.sessionId
            myIDSDKSession = response.data.sdk
            myIDCode = ""
            isLoading = false
            // The session request carried `accepted_legal_documents` and the backend
            // has already written the acceptance rows against this verification
            // (`CreateMyIdSessionController.php:52-59,71-79`, echoed back in
            // `data.legal.accepted_documents`). The on-device record has done its
            // job; keeping it would only pre-tick a later step against a version
            // the server may have moved past.
            PreAuthLegalAcceptanceStore.clear()
            legalTermsAcceptedBeforeSignIn = false
            // Same 201, one further consequence: from here the account has a
            // `LegalAcceptance` row, so leaving MyID for later can no longer strand
            // the user behind a re-acceptance gate they have no route to satisfy.
            // This is what makes "Skip for now" safe to offer on step 4 and never
            // before it (`canSkipMyIDForNow`).
            hasServerRecordedLegalAcceptance = true
            Analytics.track(
                "auth_myid_session_created",
                properties: myIDSDKDiagnosticProperties()
            )

            if let failure = MyIDSDKSessionPolicy.launchFailure(for: response.data.sdk) {
                let properties = myIDSDKDiagnosticProperties(reason: failure.rawValue)
                errorMessage = failure.messageKey.localized
                Analytics.track("auth_myid_session_rejected", properties: properties)
                clearCurrentMyIDSession()
                return
            }

            if originatingStep == 3, currentStep == originatingStep {
                go(to: 4)
            }
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            Analytics.track("auth_myid_session_failed")
        }
    }

    func completeMyID(appState: AppState) async -> Bool {
        guard !isLoading else { return false }
        let originatingStep = currentStep
        let isOnboarding: Bool
        if case .onboarding = appState.sessionState {
            isOnboarding = true
        } else {
            isOnboarding = false
        }

        let code = myIDCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return false }
        guard let verificationId = myIDVerificationId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !verificationId.isEmpty else {
            errorMessage = "auth_myid_session_missing".localized
            return false
        }

        isLoading = true
        errorMessage = nil

        do {
            let response: MyIDCompletionResponse = try await apiClient.request(
                .myIDComplete(verificationId: verificationId),
                method: "POST",
                body: MyIDCompleteRequest(code: code)
            )

            if isOnboarding {
                guard appState.beginOnboardingSession(
                    token: response.token,
                    user: response.user,
                    resumeStep: 5
                ) else {
                    isLoading = false
                    errorMessage = "auth_secure_storage_failed".localized
                    return false
                }

                appState.recordSuccessfulMyIDCompletion()
                let refreshedUser = await appState.refreshCurrentUser() ?? response.user
                guard appState.sessionState.isLoggedIn else {
                    isLoading = false
                    errorMessage = "auth_token_missing_verify_again".localized
                    return false
                }

                // MyID passed and the backend issued the identity-verified token, yet
                // `allowsVerifiedAccess` still refuses this account
                // (`IdentitySessionAccess.php:16-29`), so the steps after this one lead
                // nowhere. Say what actually happened instead of advancing into a
                // profile screen whose save 403s. `completeMyIdAuth`'s own
                // `requires_identification` is computed from `identification_status`
                // alone (`CompleteMyIdAuthController.php:118`) and cannot see this;
                // only the `/me` above can.
                if refreshedUser.identityAccessState == .accountRestricted {
                    isLoading = false
                    clearSensitiveMyIDState()
                    Self.setVerificationInProgress(false)
                    myIDTerminalFailure = .accountRestricted
                    errorMessage = MyIDTerminalFailure.accountRestricted.messageKey.localized
                    Analytics.track(
                        "auth_myid_completed",
                        properties: ["account_restricted": "true"]
                    )
                    return false
                }

                let hasDisplayName = refreshedUser.displayName?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .isEmpty == false
                let resumeStep = hasDisplayName ? 6 : 5
                appState.updateSessionUser(refreshedUser)
                appState.markOnboardingStep(resumeStep)
                if hasDisplayName {
                    fullName = refreshedUser.resolvedDisplayName
                }

                isLoading = false
                clearSensitiveMyIDState()
                Self.setVerificationInProgress(false)
                Analytics.track(
                    "auth_myid_completed",
                    properties: ["has_name": hasDisplayName ? "true" : "false"]
                )
                if originatingStep == 4, currentStep == originatingStep {
                    go(to: resumeStep)
                }
                return true
            }

            // Deferred MyID rotates the token but answers with a compact user.
            // Keep the full same-user `/me` snapshot (name, legal and balances)
            // until the refresh below replaces it.
            let sessionUser = appState.currentUser.flatMap { currentUser in
                currentUser.id == response.user.id ? currentUser : nil
            } ?? response.user
            guard appState.login(token: response.token, user: sessionUser) else {
                isLoading = false
                errorMessage = "auth_secure_storage_failed".localized
                return false
            }
            appState.recordSuccessfulMyIDCompletion()
            let refreshedUser = await appState.refreshCurrentUser()

            isLoading = false
            clearSensitiveMyIDState()
            Self.setVerificationInProgress(false)

            // Same refusal as the onboarding branch, reached from a Verify row inside
            // the app: the scan succeeded and access did not change.
            if refreshedUser?.identityAccessState == .accountRestricted {
                myIDTerminalFailure = .accountRestricted
                errorMessage = MyIDTerminalFailure.accountRestricted.messageKey.localized
                Analytics.track(
                    "auth_myid_completed",
                    properties: ["account_restricted": "true"]
                )
                return false
            }

            Analytics.track("auth_myid_completed")
            return true
        } catch {
            isLoading = false
            applyMyIDCompletionFailure(error)
            return false
        }
    }

    /// Starts the phone UI over when the user explicitly chooses a different number.
    /// The next accepted OTP replaces the limited onboarding bearer.
    func restartVerificationFromPhone() {
        errorMessage = nil
        myIDTerminalFailure = nil
        clearSensitiveMyIDState()
        requiredLegalDocuments = []
        legalDocumentsLoadGeneration += 1
        acceptedLegalTerms = false
        // This path exists to change the number, so the next OTP may authenticate a
        // different user — for whom no acceptance row exists. Same reasoning as the
        // `.signedOut` reset in `bootstrap`.
        hasServerRecordedLegalAcceptance = false
        // The document set is being refetched, so the claim that step 3's toggle
        // came from the welcome gate has nothing to point at until it is.
        legalTermsAcceptedBeforeSignIn = false
        otpCode = ""
        isPhoneOTPSent = false
        refusedOTPAttempts = 0
        // Same reason as `setPhoneDigits`: the cooldown belonged to the number
        // being abandoned, and this path exists precisely to change it.
        resendAvailableAt = nil
        phoneConfirmationExpiresAt = nil
        Self.setVerificationInProgress(false)
        Self.clearStoredPhoneChallenge()
        Analytics.track("auth_verification_restarted")
        go(to: 1)
    }

    /// §2.5 splits completion failures into three shapes the user experiences very
    /// differently, and the old single "try again" line covered all of them with the
    /// one instruction that is wrong for two.
    private func applyMyIDCompletionFailure(_ error: Error) {
        let failureCode = AuthServerErrorCode(error: error)
        let rawFailureCode = Self.serverErrorCode(from: error)
        let status = Self.serverStatus(from: error)

        if let terminalFailure = MyIDTerminalFailure(code: failureCode) {
            // The identity behind this phone, or this passport, belongs to somebody
            // else — or the account row is missing the identifier that says who it is
            // (`identity.profile.existing_pinfl_missing`, an operator-only condition).
            // The contract is explicit that retrying is not the answer, so the session
            // is dropped and the step stops offering one.
            clearCurrentMyIDSession()
            myIDTerminalFailure = terminalFailure
            errorMessage = terminalFailure.messageKey.localized
        } else if rawFailureCode == Self.sessionBindingMissingCode {
            // The other member of this family that is not about a dead verification,
            // and the one that used to cost the most. Its three server throw sites are
            // all guards over state this client cannot produce:
            // `CompleteMyIdAuthController.php:44-50` needs a non-numeric stored
            // `auth_token_id`; `CompleteMyIdVerificationAction.php:506-512` needs an
            // empty stored `subject_fingerprint`; `MyIdGateway.php:110-116` needs an
            // empty `provider_session_id`, which `MyIDSDKSessionPolicy.launchFailure`
            // already refuses to launch the SDK against
            // (`Models/User.swift:257-258`). Whichever fires, it describes MyID's own
            // answer, not anything the user did.
            //
            // So the session is deliberately KEPT and the step stays put. The server
            // message for this code literally reads "Start a new MyID verification
            // session", and obeying it spent a real face scan to recover from an
            // upstream fault (handoff §0.0 ask 8). The copy comes from
            // `ErrorMessageResolver`, which maps this code to `auth_myid_upstream_retry`
            // — reading it here rather than restating it is what stops the two halves
            // drifting apart again, which is exactly how the old "start over" line
            // survived the resolver being fixed.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        } else if Self.isSpentVerification(rawCode: rawFailureCode, status: status) {
            // Every remaining `identity.verification.*` 409 means the same thing to the
            // user: this verification cannot be completed, and only a brand-new
            // bearer-authenticated session can mint a usable code. The narrow pair this
            // branch used to match (`code_already_used`, `already_completed`) left the
            // ordinary ones — a scanned document that differs from the typed passport
            // number (`:524-530`), a code from another session (`:344-350`, `:415-423`)
            // — in the `else`, with the session still standing.
            //
            // Dropping the session is the load-bearing half. Step 4's error CTA
            // relaunches the SAME `myIDSDKSession` while one is still held
            // (`AuthVerifyOTPView.handlePrimaryAction`), and every relaunch posts a fresh
            // SDK code to the same spent `verificationId` — which earns the identical
            // 409 forever. With the session cleared, retry creates a new session.
            clearCurrentMyIDSession()
            errorMessage = Self.spentVerificationMessageKey(rawCode: rawFailureCode).localized
            go(to: 3)
        } else {
            // Everything else — most often the `identity.myid.*` family, where the
            // backend's own call to MyID failed and MyID's status is passed
            // straight through (`MyIdGateway.php:267-284`).
            //
            // The message stays generic, because for an upstream fault it is the
            // truthful one. The SESSION does not: by the time any of this runs the
            // SDK has already completed a scan and handed over its one-time code,
            // which spends the MyID session whatever the server then made of it.
            // Relaunching into it — which is exactly what step 4's retry CTA does
            // while a session is still held (`AuthVerifyOTPView:218-227`) — returns
            // vendor error 103 in under a tenth of a second, so the user taps
            // "try again" and watches it fail instantly, forever, with no camera.
            //
            // `session_binding_missing` is handled above and deliberately keeps its
            // session: there the fault is MyID's answer, not anything spent here.
            //
            // Deliberately does NOT navigate. Step 3's `.task` clears
            // `errorMessage` on arrival (`loadRequiredLegalDocuments`, and rightly
            // so — a stale line over a passport form is worse), so jumping there
            // threw the user back a screen with nothing to read and no idea what
            // had gone wrong. The reason belongs on the step that failed.
            //
            // Retry already handles the rebuild: with no session held,
            // `AuthVerifyOTPView.handlePrimaryAction` routes to step 3 itself.
            clearCurrentMyIDSession()
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }

        Analytics.track(
            "auth_myid_complete_failed",
            // The raw code keeps codes without an `AuthServerErrorCode` case out of the
            // "unmapped" bucket, which is where this one hid.
            properties: ["failure_code": failureCode?.rawValue ?? rawFailureCode ?? "unmapped"]
        )
    }

    /// Whether a completion failure leaves the SDK session unusable.
    ///
    /// Almost everything does: the scan has already happened and its code has
    /// already been presented, so the MyID session is spent regardless of what the
    /// server made of it. Exposed for the test that pins this, since getting it
    /// wrong produces a retry button that fails in 76ms with no camera and no way
    /// forward — and getting it wrong the other way spends a whole face scan to
    /// recover from somebody else's malformed response. `retainedFailureCodes` is
    /// the single list both this and `isSpentVerification` read.
    nonisolated static func completionFailureRetiresSession(rawCode: String?) -> Bool {
        guard let rawCode else { return true }
        return !retainedFailureCodes.contains(rawCode)
    }

    /// The one refusal that leaves the MyID session usable, so neither the retry
    /// path nor the copy may treat it as spent.
    ///
    /// `session_binding_missing` is an upstream fault: the only reachable throw
    /// site is in the MyID gateway, where MyID answered without a session
    /// identifier (handoff §0.0 ask 8). It consumed nothing on this device.
    ///
    /// This was a pair until the 2026-08-06 handoff. `session_not_closed` was the
    /// other member, and it is gone because the backend stopped producing it — the
    /// removal note sits above `sessionBindingMissingCode` below.
    ///
    /// `nonisolated` because `completionFailureRetiresSession` is, and reading a
    /// main-actor `let` from it is what the compiler warns about.
    private nonisolated static let retainedFailureCodes: Set<String> = [
        sessionBindingMissingCode
    ]

    /// Every refusal that says "this verification is finished with" shares this prefix.
    /// Matching the family rather than two hand-listed spellings is deliberate: the
    /// members that actually fire in normal use are the ones that were missing —
    /// `subject_mismatch` (the scanned document is not the typed passport) and the two
    /// `session_mismatch` sites — and each new one the backend adds otherwise lands in
    /// the generic branch with the spent session still held.
    private static let verificationFamilyPrefix = "identity.verification."

    /// `identity.verification.already_completed` — thrown 409 by wepay dev
    /// `app/Domain/Identity/Actions/CompleteMyIdVerificationAction.php:36-40`, and again
    /// under the row lock at :103-107, whenever the `UserIdentityVerification` row is no
    /// longer PENDING. Named here only to pick its copy; the behaviour comes from the
    /// family prefix above.
    private static let verificationAlreadyCompletedCode = "identity.verification.already_completed"

    /// `identity.verification.session_not_closed` used to live here, with a branch of
    /// its own that kept the session and asked the user to wait.
    ///
    /// It is gone because the backend can no longer produce it. Completion used to
    /// call MyID's `GET /api/v1/sdk/sessions/{id}` before exchanging the code, and
    /// that endpoint is documented as session *recovery* — for when the code is lost
    /// in transit — not as a step in the flow. Calling it was also why every dev
    /// completion failed with `identity.myid.request_failed`. Completion now goes
    /// straight from the SDK code to `GET /api/v1/sdk/data?code=`, and the handoff is
    /// explicit that this code and `identity.myid.session_job_missing` are "no longer
    /// emitted. Drop any handling." (2026-08-06 handoff §0.0, §2.5.)
    ///
    /// The binding that call provided is not lost: `subject_mismatch` still rejects a
    /// code minted by another user's session by comparing the passport MyID returns
    /// against the one the session was opened for.

    /// `MyIdGateway.php:110-116` — MyID's answer carried no session identifier, so
    /// the backend refused to go on. Two sibling throw sites exist
    /// (`CompleteMyIdAuthController.php:44-50`, `CompleteMyIdVerificationAction.php:506-512`)
    /// but both guard state this client never produces. It spells "start a new MyID
    /// session" in its server message, which is the one instruction that is wrong:
    /// nothing local is spent, and acting on it cost a real face scan (handoff §0.0
    /// ask 8). Excluded from the spent family for that reason.
    private nonisolated static let sessionBindingMissingCode = "identity.verification.session_binding_missing"

    /// `CompleteMyIdVerificationAction.php:524-530` — the scanned document is not the
    /// passport typed on step 3. An ordinary user error, not a system failure.
    private static let subjectMismatchCode = "identity.verification.subject_mismatch"

    /// A completion refusal that the same verification id can never satisfy, so the only
    /// way forward is a new session from step 3.
    ///
    /// The 404 arm is `CompleteMyIdAuthController.php:52-61`: a verification bound to a
    /// different login is reported as an unknown model, which `bootstrap/app.php:100-109`
    /// renders as `resource_not_found` — a code that means "this row is gone, refresh the
    /// list" everywhere else in the app and nothing at all on an identity step. It is
    /// matched on status, and only on this call, so `resource_not_found` keeps its
    /// global meaning.
    ///
    /// `retainedFailureCodes` is subtracted first. Its member is a 409 inside the
    /// family prefix, so a bare prefix match swept it in and answered an upstream
    /// fault with "start MyID again" — a new face scan for a session that was never
    /// spent.
    private static func isSpentVerification(rawCode: String?, status: Int?) -> Bool {
        if status == 404 { return true }
        guard let rawCode, !retainedFailureCodes.contains(rawCode) else { return false }
        return rawCode.hasPrefix(verificationFamilyPrefix)
    }

    private static func spentVerificationMessageKey(rawCode: String?) -> String {
        // The session-identity 409s and the 404 share the fallback: nothing the user
        // typed is wrong, nothing they can fix in place, and one instruction that works.
        guard let rawCode else { return "auth_myid_start_over" }

        switch rawCode {
        case AuthServerErrorCode.codeAlreadyUsed.rawValue:
            return "auth_myid_code_already_used"
        case verificationAlreadyCompletedCode:
            return "auth_myid_verification_expired"
        case subjectMismatchCode:
            // The same sentence the SDK's own code 2 produces at `setMyIDSDKError`,
            // because it is the same mistake caught one step later.
            return "auth_myid_details_mismatch"
        default:
            return "auth_myid_start_over"
        }
    }

    /// `auth.otp_invalid` — the one refusal that means "those digits were wrong", as
    /// opposed to a cooldown, a rate limit or a transport failure. `AuthServerErrorCode`
    /// has no case for it because nothing had to *act* on it before; the raw code is
    /// read here rather than adding a case the rest of the flow would ignore.
    private static let invalidOTPCode = "auth.otp_invalid"

    /// The server's machine code, straight off the typed payload — for codes this build
    /// has to act on before `AuthServerErrorCode` grows a case for them. Never parses a
    /// rendered sentence: `errorDescription` is a localized string with no code in it.
    private static func serverErrorCode(from error: Error) -> String? {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError,
              let code = payload.code?.trimmingCharacters(in: .whitespacesAndNewlines),
              !code.isEmpty else {
            return nil
        }
        return code
    }

    /// The HTTP status behind a failure, for the two answers whose *status* is the
    /// fact worth acting on rather than their code: a 429 that carried no
    /// `retry_after`, and a 404 on the MyID completion call.
    private static func serverStatus(from error: Error) -> Int? {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError else {
            return nil
        }
        return payload.status
    }

    private var isMyIDBirthDateValid: Bool {
        Self.isValidMyIDBirthDate(myIDBirthDate)
    }

    private var isMyIDPassDataValid: Bool {
        Self.isValidMyIDPassData(myIDPassData)
    }

    private var fullPhoneNumber: String? {
        guard phone.count == 9 else { return nil }
        return "998\(phone)"
    }

    private func currentDeviceId() -> String? {
        UIDevice.current.identifierForVendor?.uuidString
    }

    private func currentAppVersion() -> String? {
        let shortVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let build = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !shortVersion.isEmpty else { return nil }
        return build.isEmpty ? shortVersion : "\(shortVersion) (\(build))"
    }

    private func currentLocaleCode() -> String {
        LocalizationManager.shared.language.rawValue
    }

    private func clearCurrentMyIDSession() {
        myIDCode = ""
        myIDSessionId = nil
        myIDVerificationId = nil
        myIDSDKSession = nil
        myIDCorrelationId = nil
    }

    private func myIDSDKDiagnosticProperties(reason: String? = nil, code: Int? = nil) -> [String: String] {
        let session = myIDSDKSession
        let environment = MyIDSDKSessionPolicy.normalized(session?.environment)?.lowercased() ?? "missing"
        let contractStatus = session
            .flatMap { MyIDSDKSessionPolicy.launchFailure(for: $0) }?
            .rawValue ?? "ready"
        var properties = [
            "contract_status": contractStatus,
            "has_client_hash": MyIDSDKSessionPolicy.normalized(session?.clientHash) == nil ? "false" : "true",
            "has_client_hash_id": MyIDSDKSessionPolicy.normalized(session?.clientHashId) == nil ? "false" : "true",
            "has_session_id": MyIDSDKSessionPolicy.normalized(session?.sessionId) == nil ? "false" : "true",
            "sdk_environment": environment,
        ]

        if let reason, !reason.isEmpty {
            properties["failure_stage"] = reason
        }
        if let code {
            properties["sdk_error_code"] = String(code)
        }
        if let correlationId = MyIDSDKSessionPolicy.normalized(myIDCorrelationId) {
            properties["correlation_id"] = String(correlationId.prefix(128))
        }

        return properties
    }

    private func clearSensitiveMyIDState() {
        clearCurrentMyIDSession()
        myIDBirthDate = ""
        myIDPassData = ""
        phoneConfirmationExpiresAt = nil
    }

    func fetchCurrentUser() async {
        do {
            let user: User = try await apiClient.request(.me)
            await MainActor.run {
                if self.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    // A chosen name wins over the passport name here too: the step is
                    // asking what contacts should see, and re-offering the legal name to
                    // someone who already picked something else reads as a rollback.
                    self.fullName = user.resolvedDisplayName
                }
            }
        } catch {
#if DEBUG
            print("Failed to fetch current user: \(error)")
#endif
            // Don't show error, just keep field empty
        }
    }
    
    func updateProfile(appState: AppState) async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        let normalizedFullName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedFullName.isEmpty else { return }

        // `PUT /me/name` sits behind `identity.verified` (`routes/api.php:145,148`),
        // which a non-ACTIVE account fails on `status` alone
        // (`IdentitySessionAccess.php:16-29`). A suspended account that has already
        // passed MyID resumes onboarding here, so without this the one sentence it
        // gets on the last reachable step is the 403's "Verify your identity with
        // MyID" — the false explanation this whole state exists to stop repeating.
        guard appState.accountRestriction == nil else {
            errorMessage = MyIDTerminalFailure.accountRestricted.messageKey.localized
            AppHaptics.error()
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            // This optional-onboarding step always edits the public display name.
            // Sending first/last would either alter an unverified user's future legal
            // identity or 409 once MyID has locked it, so send the one field this screen
            // actually means.
            let body = ["display_name": normalizedFullName]
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)

            isLoading = false
            await MainActor.run {
                // The answer is a trimmed user (no identification, legal or balance
                // block); merging keeps the session user whole.
                let mergedUser = appState.currentUser?.withDisplayName(response.data.displayName)
                appState.updateSessionUser(mergedUser ?? response.data)
                appState.markOnboardingStep(6)
            }
            // Confirm the saved profile with the same success tap every other
            // completed outcome fires, closing the error/success asymmetry.
            AppHaptics.success()
            Analytics.track("auth_profile_updated")
            if originatingStep == 5, currentStep == originatingStep {
                go(to: 6)
            }
        } catch {
            isLoading = false
            // Keep the specific "profile did not save" line, but let a server that
            // explained itself (a locked name, a validation rule) be heard.
            let readableMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorMessage = readableMessage == ErrorMessageResolver.fallbackMessage
                ? "error_update_profile".localized
                : readableMessage
#if DEBUG
            print("Profile update error: \(error)")
#endif
        }
    }
    
    func skipProfileSetup(appState: AppState) async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        isLoading = true
        errorMessage = nil

        // Skipping writes nothing: the `/me` call only refreshes the snapshot.
        // Letting it gate the step stranded an offline user on step 5, which has
        // no Back button and no second exit. The refresh is best-effort and the
        // step advances either way — a 401 still tears the session down through
        // `.apiSessionExpired`, and `bootstrap` puts the flow back on step 1.
        do {
            let user: User = try await apiClient.request(.me)
            await MainActor.run { appState.updateSessionUser(user) }
        } catch {
#if DEBUG
            print("Skip profile refresh error: \(error)")
#endif
        }

        isLoading = false
        await MainActor.run { appState.markOnboardingStep(6) }
        Analytics.track("auth_profile_skipped")
        if originatingStep == 5, currentStep == originatingStep {
            go(to: 6)
        }
    }

    func completeAuth(appState: AppState, didSyncContacts: Bool = false) async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        let token = tokenStore.getToken() ?? ""
        guard !token.isEmpty else {
            isLoading = false
            errorMessage = "auth_token_missing_verify_again".localized
            return
        }

        do {
            let user: User
            if let currentUser = appState.currentUser {
                user = currentUser
            } else {
                user = try await apiClient.request(.me)
            }

            isLoading = false
            guard appState.login(token: token, user: user) else {
                isLoading = false
                errorMessage = "auth_secure_storage_failed".localized
                return
            }
            appState.setContactsSyncStatus(synced: didSyncContacts)
            Analytics.track("auth_completed", properties: ["contacts_synced": didSyncContacts ? "true" : "false"])
        } catch {
            isLoading = false
            // Same misattribution as the step before: a rejected token is not a
            // connection problem, and the resolver already has localized copy for the
            // codes this call can answer with.
            let readableMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorMessage = readableMessage == ErrorMessageResolver.fallbackMessage
                ? "failed_complete_signin".localized
                : readableMessage
#if DEBUG
            print("Complete auth error: \(error)")
#endif
        }
    }
}
