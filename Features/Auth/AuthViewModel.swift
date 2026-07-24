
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
            showsVerificationRestartNotice = Self.wasVerificationInProgress()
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
        errorMessage = nil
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

    func setMyIDSDKError(_ message: String, code: Int? = nil, reason: String = "unknown") {
        let diagnosticProperties = myIDSDKDiagnosticProperties(reason: reason, code: code)
        if code == 2 || message.lowercased().contains("pasport") {
            clearCurrentMyIDSession()
            errorMessage = "auth_myid_details_mismatch".localized
            go(to: 3)
        } else {
            errorMessage = message
        }
        Analytics.track("auth_myid_sdk_failed", properties: diagnosticProperties)
    }

    var canStartMyIDSession: Bool {
        phoneConfirmed && phoneConfirmationToken?.isEmpty == false && acceptedLegalTerms && isMyIDBirthDateValid && isMyIDPassDataValid
    }

    var canRequestOTP: Bool {
        phone.count == 9
    }

    var canVerifyOTP: Bool {
        isPhoneOTPSent && phone.count == 9 && otpCode.count == 6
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
            isLoading = false
            // Users double-tap resend when SMS is slow; a visible cooldown
            // sets the expectation the backend already enforces.
            resendAvailableAt = Date().addingTimeInterval(60)
            // Steps 1-4 cannot be resumed after a relaunch; remember that an
            // attempt was under way so the restart can be explained.
            Self.setVerificationInProgress(true)
            Analytics.track("auth_otp_requested")
            if originatingStep == 1, currentStep == originatingStep {
                go(to: 2)
            }
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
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
                errorMessage = "auth_phone_confirmation_failed".localized
                AppHaptics.error()
                return
            }
            phone = String(response.data.phone.filter(\.isNumber).suffix(9))
            phoneConfirmed = response.data.phoneConfirmed
            phoneConfirmationToken = response.data.phoneConfirmationToken
            phoneConfirmationExpiresAt = response.data.expiresAt
            isLoading = false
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            AppHaptics.error()
            Analytics.track("auth_otp_verify_failed")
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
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
              let phoneConfirmationToken = phoneConfirmationToken?.trimmingCharacters(in: .whitespacesAndNewlines),
              !phoneConfirmationToken.isEmpty else {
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

        do {
            let request = MyIDSessionRequest(
                acceptedLegalDocuments: acceptedDocuments,
                phoneNumber: fullPhoneNumber,
                phoneConfirmationToken: phoneConfirmationToken,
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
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
            let hasName = user.firstName?.isEmpty == false || user.lastName?.isEmpty == false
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
                fullName = user.fullName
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("auth_myid_complete_failed")
        }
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
                if self.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   let firstName = user.firstName,
                   let lastName = user.lastName {
                    self.fullName = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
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
        
        let components = normalizedFullName.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        let firstName = String(components.first ?? "")
        let lastName = components.count > 1 ? String(components[1]) : ""
        
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)
            
            isLoading = false
            await MainActor.run {
                appState.updateSessionUser(response.data)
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
            errorMessage = "error_update_profile".localized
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
            errorMessage = "error_fetch_user".localized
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
            errorMessage = "failed_complete_signin".localized
#if DEBUG
            print("Complete auth error: \(error)")
#endif
        }
    }
}
