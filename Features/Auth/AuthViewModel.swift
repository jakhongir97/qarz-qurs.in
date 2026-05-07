
import Foundation
import SwiftUI
import UIKit

@MainActor
class AuthViewModel: ObservableObject {
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let defaults: UserDefaults
    private static let pendingMyIDAuthSessionKey = "auth.pending_myid_session"
    
    @Published var phone: String = ""
    @Published var otpCode: String = ""
    @Published var isPhoneOTPSent: Bool = false
    @Published var phoneConfirmationToken: String?
    @Published var phoneConfirmationExpiresAt: String?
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

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        defaults: UserDefaults = .standard
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.defaults = defaults
    }

    func go(to step: Int) {
        let normalizedStep = min(max(step, 1), 6)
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
            if restorePendingMyIDSessionIfValid() {
                return
            }
            navDirection = .back
            currentStep = 1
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
            myIDBirthDate = ""
            myIDPassData = ""
            requiredLegalDocuments = []
            acceptedLegalTerms = false
            fullName = ""
            errorMessage = nil
        case .authenticated:
            clearPendingMyIDSession()
            break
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
        myIDBirthDate = Self.formattedBirthDateInput(from: rawValue)
    }

    func setMyIDPassData(from rawValue: String) {
        errorMessage = nil
        myIDPassData = Self.normalizedPassDataInput(from: rawValue)
    }

    func setMyIDSDKError(_ message: String, code: Int? = nil) {
        if code == 2 || message.lowercased().contains("pasport") {
            clearCurrentMyIDSession()
            errorMessage = "Passport data or date of birth does not match MyID records. Check both fields and try again."
            withAnimation {
                go(to: 3)
            }
        } else {
            errorMessage = message
        }
        Analytics.track("auth_myid_sdk_failed")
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
        let digits = rawValue.filter(\.isNumber).prefix(8)
        let string = String(digits)
        guard !string.isEmpty else { return "" }

        var parts: [Substring] = []
        let yearEnd = string.index(string.startIndex, offsetBy: min(4, string.count))
        parts.append(string[..<yearEnd])

        if string.count > 4 {
            let monthEnd = string.index(string.startIndex, offsetBy: min(6, string.count))
            parts.append(string[yearEnd..<monthEnd])
        }

        if string.count > 6 {
            let dayStart = string.index(string.startIndex, offsetBy: 6)
            parts.append(string[dayStart...])
        }

        return parts.map(String.init).joined(separator: "-")
    }

    nonisolated static func normalizedPassDataInput(from rawValue: String) -> String {
        var prefix = ""
        var numberSuffix = ""

        for character in rawValue.uppercased() {
            if prefix.count < 2 {
                if "ABCDEFGHIJKLMNOPQRSTUVWXYZ".contains(character) {
                    prefix.append(character)
                }
            } else if character.isNumber {
                numberSuffix.append(character)
            }

            if prefix.count == 2, numberSuffix.count == 7 {
                break
            }
        }

        return prefix + numberSuffix
    }

    nonisolated static func isValidMyIDBirthDate(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 10 else { return false }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false

        guard let date = formatter.date(from: trimmed) else { return false }
        return date <= Date()
    }

    nonisolated static func isValidMyIDPassData(_ value: String) -> Bool {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return normalized.range(of: "^[A-Z]{2}\\d{7}$", options: .regularExpression) != nil
    }

    // MARK: - API Calls

    func requestOTP() async {
        guard let fullPhoneNumber else {
            errorMessage = "Enter a valid phone number."
            return
        }

        isLoading = true
        errorMessage = nil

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
            Analytics.track("auth_otp_requested")
            withAnimation {
                go(to: 2)
            }
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("auth_otp_request_failed")
        }
    }

    func verifyOTP() async {
        guard let fullPhoneNumber else {
            errorMessage = "Enter a valid phone number."
            return
        }

        let code = otpCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.count == 6 else {
            errorMessage = "Enter the 6-digit code."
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
                errorMessage = "Phone confirmation failed. Try the code again."
                return
            }
            phone = String(response.data.phone.filter(\.isNumber).suffix(9))
            phoneConfirmed = response.data.phoneConfirmed
            phoneConfirmationToken = response.data.phoneConfirmationToken
            phoneConfirmationExpiresAt = response.data.expiresAt
            isLoading = false
            Analytics.track("auth_otp_verified")

            withAnimation {
                go(to: 3)
            }
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("auth_otp_verify_failed")
        }
    }

    func loadRequiredLegalDocuments() async {
        guard requiredLegalDocuments.isEmpty else { return }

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
        if requiredLegalDocuments.isEmpty {
            await loadRequiredLegalDocuments()
        }

        guard acceptedLegalTerms else {
            errorMessage = "Please accept the required terms to continue."
            return
        }

        guard phoneConfirmed,
              let fullPhoneNumber,
              let phoneConfirmationToken = phoneConfirmationToken?.trimmingCharacters(in: .whitespacesAndNewlines),
              !phoneConfirmationToken.isEmpty else {
            errorMessage = "Confirm your phone number before starting MyID."
            withAnimation {
                go(to: 1)
            }
            return
        }

        guard isMyIDBirthDateValid else {
            errorMessage = "Enter date of birth as YYYY-MM-DD."
            return
        }

        let normalizedPassData = myIDPassData.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard isMyIDPassDataValid else {
            errorMessage = "Enter passport data as two Latin letters and seven digits, for example AD1234567."
            return
        }

        let acceptedDocuments = requiredLegalDocuments.map(\.acceptedRequest)
        guard !acceptedDocuments.isEmpty || requiredLegalDocuments.isEmpty else {
            errorMessage = "Required legal terms are not loaded."
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let request = MyIDSessionRequest(
                acceptedLegalDocuments: acceptedDocuments,
                phoneNumber: fullPhoneNumber,
                phoneConfirmationToken: phoneConfirmationToken,
                birthDate: myIDBirthDate,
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
            myIDVerificationId = response.data.verificationId
            myIDSessionId = response.data.sdk.sessionId
            myIDSDKSession = response.data.sdk
            myIDCode = ""
            persistPendingMyIDSession()
            isLoading = false
            Analytics.track("auth_myid_session_created")
            withAnimation {
                go(to: 4)
            }
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("auth_myid_session_failed")
        }
    }

    func completeMyID(appState: AppState) async {
        let code = myIDCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        guard let verificationId = myIDVerificationId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !verificationId.isEmpty else {
            errorMessage = "Missing MyID verification session. Please start again."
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

            tokenStore.saveToken(response.token)
            let user = await refreshedAuthenticatedUser(fallback: response.user)
            let hasName = user.firstName?.isEmpty == false || user.lastName?.isEmpty == false
            let resumeStep = hasName ? 6 : 5
            await MainActor.run {
                appState.beginOnboardingSession(
                    token: response.token,
                    user: user,
                    resumeStep: resumeStep
                )
            }

            isLoading = false
            clearPendingMyIDSession()
            Analytics.track("auth_myid_completed", properties: ["has_name": hasName ? "true" : "false"])

            if hasName {
                fullName = user.fullName
                withAnimation {
                    go(to: 6)
                }
                return
            }

            withAnimation {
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

    private func persistPendingMyIDSession() {
        guard let verificationId = myIDVerificationId,
              let sdkSession = myIDSDKSession else {
            clearPendingMyIDSession()
            return
        }

        let session = PendingMyIDAuthSession(
            verificationId: verificationId,
            sessionId: myIDSessionId,
            sdkSession: sdkSession,
            birthDate: myIDBirthDate,
            passData: myIDPassData,
            requiredLegalDocuments: requiredLegalDocuments,
            acceptedLegalTerms: acceptedLegalTerms,
            createdAt: Date()
        )

        guard let data = try? JSONEncoder().encode(session) else { return }
        defaults.set(data, forKey: Self.pendingMyIDAuthSessionKey)
    }

    private func restorePendingMyIDSessionIfValid() -> Bool {
        guard let data = defaults.data(forKey: Self.pendingMyIDAuthSessionKey),
              let session = try? JSONDecoder().decode(PendingMyIDAuthSession.self, from: data) else {
            clearPendingMyIDSession()
            return false
        }

        guard session.isValid else {
            clearPendingMyIDSession()
            return false
        }

        myIDVerificationId = session.verificationId
        myIDSessionId = session.sessionId ?? session.sdkSession.sessionId
        myIDSDKSession = session.sdkSession
        myIDBirthDate = session.birthDate
        myIDPassData = session.passData
        requiredLegalDocuments = session.requiredLegalDocuments
        acceptedLegalTerms = session.acceptedLegalTerms
        myIDCode = ""
        errorMessage = nil

        if currentStep != 4 {
            navDirection = .forward
            currentStep = 4
        }

        return true
    }

    private func clearPendingMyIDSession() {
        defaults.removeObject(forKey: Self.pendingMyIDAuthSessionKey)
    }

    private func clearCurrentMyIDSession() {
        myIDCode = ""
        myIDSessionId = nil
        myIDVerificationId = nil
        myIDSDKSession = nil
        clearPendingMyIDSession()
    }

    func fetchCurrentUser() async {
        do {
            let user: User = try await apiClient.request(.me)
            await MainActor.run {
                // Auto-fill fullName if user has first/last name
                if let firstName = user.firstName, let lastName = user.lastName {
                    self.fullName = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
                }
            }
        } catch {
            print("Failed to fetch current user: \(error)")
            // Don't show error, just keep field empty
        }
    }
    
    func updateProfile(appState: AppState) async {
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
            Analytics.track("auth_profile_updated")
            withAnimation {
                go(to: 6)
            }
        } catch {
            isLoading = false
            errorMessage = "error_update_profile".localized
            print("Profile update error: \(error)")
        }
    }
    
    func skipProfileSetup(appState: AppState) async {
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
            withAnimation {
                go(to: 6)
            }
        } catch {
            isLoading = false
            errorMessage = "error_fetch_user".localized
            print("Skip profile error: \(error)")
        }
    }

    func completeAuth(appState: AppState, didSyncContacts: Bool = false) async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        let token = tokenStore.getToken() ?? ""
        guard !token.isEmpty else {
            isLoading = false
            errorMessage = "Missing auth token. Please verify with MyID again."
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
            appState.login(token: token, user: user)
            appState.setContactsSyncStatus(synced: didSyncContacts)
            Analytics.track("auth_completed", properties: ["contacts_synced": didSyncContacts ? "true" : "false"])
        } catch {
            isLoading = false
            errorMessage = "failed_complete_signin".localized
            print("Complete auth error: \(error)")
        }
    }
}

private struct PendingMyIDAuthSession: Codable {
    let verificationId: String
    let sessionId: String?
    let sdkSession: MyIDSDKSession
    let birthDate: String
    let passData: String
    let requiredLegalDocuments: [LegalDocument]
    let acceptedLegalTerms: Bool
    let createdAt: Date

    var isValid: Bool {
        let ttl = TimeInterval(max(sdkSession.expiresInSeconds ?? 600, 60))
        return Date() < createdAt.addingTimeInterval(ttl)
    }
}
