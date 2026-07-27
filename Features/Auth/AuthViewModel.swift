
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
    @Published var phoneConfirmationToken: String?
    @Published var phoneConfirmationExpiresAt: String?
    @Published var resendAvailableAt: Date?
    @Published var phoneConfirmed: Bool = false
    @Published var myIDCode: String = ""
    @Published var myIDSessionId: String?
    @Published var myIDVerificationId: String?
    @Published var myIDSDKSession: MyIDSDKSession?
    @Published var myIDBirthDate: String = ""
    @Published var myIDPassData: String = ""
    @Published var requiredLegalDocuments: [LegalDocument] = []
    @Published var acceptedLegalTerms: Bool = false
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
    /// True on relaunch when the app was killed mid-verification. Nothing about
    /// the attempt is resumable before MyID completes, so the restart is
    /// deliberate — it just has to be said out loud instead of silently
    /// dropping the user back on a blank phone screen.
    @Published private(set) var showsVerificationRestartNotice = false

    /// Non-sensitive marker: only that a verification was in flight, never any
    /// phone number, code, or document data.
    private static let verificationInProgressKey = "auth.verificationInProgress"

    /// Local stand-in for the resend cooldown the backend enforces. Used only when the
    /// answer carried no `retry_after` of its own.
    private static let assumedResendCooldownSeconds: TimeInterval = 60

    /// When the current SMS code stops being accepted, if the API said so.
    var phoneConfirmationExpiresDate: Date? {
        DateParser.parse(phoneConfirmationExpiresAt)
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
        case .signedOut:
            // A token rejected mid-onboarding tears the session down and swaps the whole
            // tree back to the start with nothing said. `completeMyID` has already
            // cleared the relaunch marker by the time step 5 or 6 can 401, so the step
            // this view model was standing on is the only remaining evidence that this
            // was a reset rather than a first launch.
            showsVerificationRestartNotice = Self.wasVerificationInProgress() || currentStep > 1
            Self.setVerificationInProgress(false)
            navDirection = .back
            currentStep = 1
            isLoading = false
            phone = ""
            otpCode = ""
            isPhoneOTPSent = false
            phoneConfirmationToken = nil
            phoneConfirmationExpiresAt = nil
            phoneConfirmed = false
            myIDCode = ""
            myIDSessionId = nil
            myIDVerificationId = nil
            myIDSDKSession = nil
            myIDCorrelationId = nil
            myIDBirthDate = ""
            myIDPassData = ""
            requiredLegalDocuments = []
            acceptedLegalTerms = false
            fullName = ""
            errorMessage = nil
            myIDTerminalFailure = nil
            refusedOTPAttempts = 0
        case .authenticated:
            break
        }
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
            phoneConfirmationToken = nil
            phoneConfirmationExpiresAt = nil
            phoneConfirmed = false
            if isPhoneOTPSent {
                otpCode = ""
            }
            isPhoneOTPSent = false
            // The refusals belonged to the challenge this edit just abandoned.
            refusedOTPAttempts = 0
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

    /// The confirmation token is spent by the first `POST /auth/myid/session` (§2.4),
    /// so a second attempt can only start from a fresh SMS. Steps that would otherwise
    /// replay the dead token ask for the phone step instead of failing generically.
    var needsPhoneReconfirmation: Bool {
        !phoneConfirmed || MyIDSDKSessionPolicy.normalized(phoneConfirmationToken) == nil
    }

    var canStartMyIDSession: Bool {
        !needsPhoneReconfirmation && acceptedLegalTerms && isMyIDBirthDateValid && isMyIDPassDataValid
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
            phoneConfirmed = false
            phoneConfirmationToken = nil
            phoneConfirmationExpiresAt = response.data.expiresAt
            otpCode = ""
            // A fresh code is a fresh allowance; the previous challenge's refusals
            // must not carry the warning over onto it.
            refusedOTPAttempts = 0
            isLoading = false
            // Users double-tap resend when SMS is slow; a visible cooldown
            // sets the expectation the backend already enforces.
            resendAvailableAt = Date().addingTimeInterval(Self.assumedResendCooldownSeconds)
            // Steps 1-4 cannot be resumed after a relaunch; remember that an
            // attempt was under way so the restart can be explained.
            Self.setVerificationInProgress(true)
            Analytics.track("auth_otp_requested")
            if originatingStep == 1, currentStep == originatingStep {
                go(to: 2)
            }
        } catch {
            isLoading = false
            // A refused send is the one answer that states the real wait
            // (`auth.otp_resend_cooldown` / 429 carry `retry_after`). Honour it, so the
            // resend button is locked for as long as the server actually says and not
            // for a local minute it invented.
            if let advisedWait = AuthRetryAdvice.seconds(from: error) {
                resendAvailableAt = Date().addingTimeInterval(advisedWait)
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            Analytics.track("auth_otp_request_failed")
        }
    }

    func verifyOTP() async {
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

        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<OTPVerificationPayload> = try await apiClient.request(
                .verifyOTP,
                method: "POST",
                body: OTPVerificationRequest(phone: fullPhoneNumber, code: code)
            )
            guard response.data.phoneConfirmed else {
                isLoading = false
                otpCode = ""
                // A 200 that does not confirm still spent an attempt on the
                // challenge, so it counts the same as an outright refusal.
                refusedOTPAttempts += 1
                errorMessage = "auth_phone_confirmation_failed".localized
                AppHaptics.error()
                return
            }
            phone = String(response.data.phone.filter(\.isNumber).suffix(9))
            phoneConfirmed = response.data.phoneConfirmed
            phoneConfirmationToken = response.data.phoneConfirmationToken
            phoneConfirmationExpiresAt = response.data.expiresAt
            isLoading = false
            refusedOTPAttempts = 0
            // The step auto-submits on the sixth digit and only buzzed on
            // failure; confirm the accepted code with a matching success tap.
            AppHaptics.success()
            Analytics.track("auth_otp_verified")

            if originatingStep == 2, currentStep == originatingStep {
                go(to: 3)
            }
        } catch {
            isLoading = false
            // Six wrong digits stay rendered until the user backspaces through
            // an invisible field, and a mistyped code otherwise feels exactly
            // like a network stall. Clear the row and say so physically.
            otpCode = ""
            let failureCode = AuthServerErrorCode(error: error)
            if failureCode == .otpAttemptsExceeded {
                // After 5 wrong codes the challenge is burned and even the correct code
                // is refused (§2.2). Drop the sent state so the step stops auto-firing
                // the sixth digit into a dead challenge, and hand the countdown the
                // server's own `retry_after`: the local clock is only wound on a
                // successful send, so resend — the one action that still works — would
                // otherwise sit behind a stale or missing timer.
                isPhoneOTPSent = false
                phoneConfirmed = false
                phoneConfirmationToken = nil
                phoneConfirmationExpiresAt = nil
                resendAvailableAt = Date().addingTimeInterval(
                    AuthRetryAdvice.seconds(from: error) ?? Self.assumedResendCooldownSeconds
                )
                // The challenge is gone, so the "this code will stop working" warning
                // has nothing left to warn about — the exhausted line replaces it.
                refusedOTPAttempts = 0
                errorMessage = "auth_otp_attempts_exhausted".localized
            } else {
                // Only a code the server actually rejected counts. A dropped
                // connection or a 500 spends no attempt, and treating it as one would
                // warn about a limit the user is nowhere near.
                if Self.serverErrorCode(from: error) == Self.invalidOTPCode {
                    refusedOTPAttempts += 1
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

    func loadRequiredLegalDocuments() async {
        guard !isLoading, requiredLegalDocuments.isEmpty else { return }

        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<LegalRequiredPayload> = try await apiClient.request(.legalRequired(context: "auth"))
            requiredLegalDocuments = response.data.requiredDocuments
            acceptedLegalTerms = response.data.acceptanceRequired == false && response.data.requiredDocuments.isEmpty
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func startMyIDSession() async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        if requiredLegalDocuments.isEmpty {
            await loadRequiredLegalDocuments()
        }

        guard acceptedLegalTerms else {
            errorMessage = "auth_accept_required_terms".localized
            return
        }

        guard phoneConfirmed,
              let fullPhoneNumber,
              // Deliberately NOT shadowing `phoneConfirmationToken`: the token is
              // single-use, so the code below has to null the stored property the
              // moment the session consumes it, and a same-name binding would
              // silently retarget those writes at this local copy.
              let confirmedPhoneToken = phoneConfirmationToken?.trimmingCharacters(in: .whitespacesAndNewlines),
              !confirmedPhoneToken.isEmpty else {
            errorMessage = "auth_confirm_phone_before_myid".localized
            go(to: 1)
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
                phoneNumber: fullPhoneNumber,
                phoneConfirmationToken: confirmedPhoneToken,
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
            // §2.4: this call consumed the phone confirmation token. Holding on to it
            // means every later retry — an SDK failure, a rejected session payload, a
            // second run at this step — re-sends a token the backend has already
            // buried, which comes back as a generic `auth.phone_confirmation_required`
            // with no way forward. Forget it here, while the reason is still local, so
            // `needsPhoneReconfirmation` routes retries back to a fresh SMS.
            phoneConfirmationToken = nil
            phoneConfirmationExpiresAt = nil
            phoneConfirmed = false
            myIDCorrelationId = response.data.correlationId
            myIDVerificationId = response.data.verificationId
            myIDSessionId = response.data.sdk.sessionId
            myIDSDKSession = response.data.sdk
            myIDCode = ""
            isLoading = false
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
            if AuthServerErrorCode(error: error) == .phoneConfirmationRequired {
                // The token is already spent — a retry after a session that landed
                // server-side but never reached us, or a challenge that expired. Drop it
                // rather than posting it a third time for the same refusal, and name the
                // step that can hand out a new one.
                phoneConfirmationToken = nil
                phoneConfirmationExpiresAt = nil
                phoneConfirmed = false
                errorMessage = "auth_confirm_phone_before_myid".localized
            } else {
                errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            }
            Analytics.track("auth_myid_session_failed")
        }
    }

    func completeMyID(appState: AppState) async {
        guard !isLoading else { return }
        let originatingStep = currentStep

        let code = myIDCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        guard let verificationId = myIDVerificationId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !verificationId.isEmpty else {
            errorMessage = "auth_myid_session_missing".localized
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let response: MyIDCompletionResponse = try await apiClient.request(
                .myIDComplete(verificationId: verificationId),
                method: "POST",
                body: MyIDCompleteRequest(code: code)
            )

            guard tokenStore.saveToken(response.token) else {
                isLoading = false
                errorMessage = "auth_secure_storage_failed".localized
                return
            }
            let user = await refreshedAuthenticatedUser(fallback: response.user)
            // MyID always fills the legal first/last name, so gating the profile step on
            // those skipped it for every verified user — i.e. always. §4.5: that step is
            // about `display_name`, so `display_name` is what decides whether it still
            // has a job to do.
            let hasName = user.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            let resumeStep = hasName ? 6 : 5
            await MainActor.run {
                let didBeginSession = appState.beginOnboardingSession(
                    token: response.token,
                    user: user,
                    resumeStep: resumeStep
                )
                if !didBeginSession {
                    errorMessage = "auth_secure_storage_failed".localized
                }
            }

            guard errorMessage == nil else {
                isLoading = false
                return
            }

            isLoading = false
            clearSensitiveMyIDState()
            // From here the session resumes on relaunch, so the restart notice
            // no longer applies.
            Self.setVerificationInProgress(false)
            Analytics.track("auth_myid_completed", properties: ["has_name": hasName ? "true" : "false"])

            if hasName {
                fullName = user.resolvedDisplayName
                if originatingStep == 4, currentStep == originatingStep {
                    go(to: 6)
                }
                return
            }

            if originatingStep == 4, currentStep == originatingStep {
                go(to: 5)
            }
        } catch {
            isLoading = false
            applyMyIDCompletionFailure(error)
        }
    }

    /// §2.5 splits completion failures into three shapes the user experiences very
    /// differently, and the old single "try again" line covered all of them with the
    /// one instruction that is wrong for two.
    private func applyMyIDCompletionFailure(_ error: Error) {
        let failureCode = AuthServerErrorCode(error: error)
        let rawFailureCode = Self.serverErrorCode(from: error)
        let isSpentVerification = failureCode == .codeAlreadyUsed
            || rawFailureCode == Self.verificationAlreadyCompletedCode

        if let terminalFailure = MyIDTerminalFailure(code: failureCode) {
            // The identity behind this phone, or this passport, belongs to somebody
            // else. The contract is explicit that retrying is not the answer, so the
            // session is dropped and the step stops offering one.
            clearCurrentMyIDSession()
            myIDTerminalFailure = terminalFailure
            errorMessage = terminalFailure.messageKey.localized
        } else if isSpentVerification {
            // Two spellings of one dead end, and the same move out of both: the SDK code
            // was already exchanged, or the verification row itself is no longer PENDING.
            // Only a brand-new session can mint a usable code, and starting a session
            // needs a phone confirmation token that this run has already spent — so the
            // honest restart point is the SMS step.
            //
            // Dropping the session is the load-bearing half. Step 4's error CTA
            // relaunches the SAME `myIDSDKSession` while one is still held
            // (`AuthVerifyOTPView.handlePrimaryAction`), and every relaunch posts a fresh
            // SDK code to the same spent `verificationId` — which earns the identical
            // 409 forever. With the session cleared, the retry path leads to a fresh
            // `POST /auth/myid/session` instead, which is the only thing that recovers.
            clearCurrentMyIDSession()
            errorMessage = failureCode == .codeAlreadyUsed
                ? "auth_myid_code_already_used".localized
                : "auth_myid_verification_expired".localized
            go(to: needsPhoneReconfirmation ? 1 : 3)
        } else {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }

        Analytics.track(
            "auth_myid_complete_failed",
            // The raw code keeps codes without an `AuthServerErrorCode` case out of the
            // "unmapped" bucket, which is where this one hid.
            properties: ["failure_code": failureCode?.rawValue ?? rawFailureCode ?? "unmapped"]
        )
    }

    /// `identity.verification.already_completed` — thrown 409 by wepay dev
    /// `app/Domain/Identity/Actions/CompleteMyIdVerificationAction.php:36-40`, and again
    /// under the row lock at :103-107, whenever the `UserIdentityVerification` row is no
    /// longer PENDING.
    ///
    /// It means the same thing to the user as `identity.verification.code_already_used`
    /// (:196, :340) — this verification is spent — but `AuthServerErrorCode` has no case
    /// for it, so it fell through to the generic branch and left the session standing.
    /// `ErrorMessageResolver` already localizes it (`auth_myid_verification_expired`);
    /// what was missing was the *behaviour*, which is what this constant restores.
    private static let verificationAlreadyCompletedCode = "identity.verification.already_completed"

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

    /// The retry path out of a spent confirmation token: the details the user already
    /// typed survive, only the phone leg is redone.
    func restartPhoneConfirmation() {
        errorMessage = "auth_confirm_phone_before_myid".localized
        myIDTerminalFailure = nil
        clearCurrentMyIDSession()
        go(to: 1)
    }

    /// The only move left after a terminal §2.5 answer: this number (or this passport)
    /// is spoken for, so the run starts over on a different one.
    func restartWithDifferentPhone() {
        // Carry the reason across the reset. Without it step 1 comes back completely
        // blank — `showsVerificationRestartNotice` is false on this path — and the
        // obvious next move is to retype the number that was just refused. The
        // assignment has to come last because `setPhoneDigits` nils `errorMessage`.
        let terminalReasonKey = myIDTerminalFailure?.messageKey
        myIDTerminalFailure = nil
        errorMessage = nil
        clearCurrentMyIDSession()
        setPhoneDigits(from: "")
        otpCode = ""
        isPhoneOTPSent = false
        resendAvailableAt = nil
        go(to: 1)
        errorMessage = terminalReasonKey?.localized
    }

    private func refreshedAuthenticatedUser(fallback user: User) async -> User {
        do {
            return try await apiClient.request(.me)
        } catch {
#if DEBUG
            print("Failed to refresh user after MyID completion: \(error)")
#endif
            return user
        }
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
        phoneConfirmationToken = nil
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
        
        isLoading = true
        errorMessage = nil

        do {
            // §4.5: this step runs after MyID, so the legal name is locked. Splitting the
            // typed name back into first/last only works because the backend quietly
            // reroutes that pair to `display_name` for verified users — and sending it
            // *alongside* `display_name` is read as an attempt on the legal name and
            // 409s. Send the one field this screen actually means.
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

        do {
            let user: User = try await apiClient.request(.me)
            isLoading = false
            await MainActor.run {
                appState.updateSessionUser(user)
                appState.markOnboardingStep(6)
            }
            Analytics.track("auth_profile_skipped")
            if originatingStep == 5, currentStep == originatingStep {
                go(to: 6)
            }
        } catch {
            isLoading = false
            // A 401, a 403 or any mapped machine code used to print "Pull down to
            // refresh" on a scaffold that has no refresh control at all. Mirror
            // `updateProfile`: let a server that explained itself be heard, and fall
            // back to copy this step can actually act on.
            let readableMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorMessage = readableMessage == ErrorMessageResolver.fallbackMessage
                ? "failed_complete_signin".localized
                : readableMessage
#if DEBUG
            print("Skip profile error: \(error)")
#endif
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
