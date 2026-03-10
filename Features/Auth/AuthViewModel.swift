
import Foundation
import SwiftUI

@MainActor
class AuthViewModel: ObservableObject {
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let defaults: UserDefaults
    private let onboardingStepKey = "auth_onboarding_step"
    
    @Published var phone: String = ""
    @Published var otpCode: String = ""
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
        let savedStep = defaults.integer(forKey: onboardingStepKey)
        if (1...4).contains(savedStep), savedStep != 0 {
            currentStep = savedStep
        }
    }

    func go(to step: Int) {
        let normalizedStep = min(max(step, 1), 4)
        navDirection = (normalizedStep >= currentStep) ? .forward : .back
        currentStep = normalizedStep
        defaults.set(normalizedStep, forKey: onboardingStepKey)
    }

    func goNext() { go(to: currentStep + 1) }
    func goBack() { go(to: currentStep - 1) }

    func bootstrap(appState: AppState) {
        if appState.isLoggedIn && !appState.isOnboardingComplete {
            let savedStep = defaults.integer(forKey: onboardingStepKey)
            let resumeStep = (3...4).contains(savedStep) ? savedStep : 3
            if currentStep != resumeStep {
                go(to: resumeStep)
            }
        } else if !appState.isLoggedIn {
            defaults.removeObject(forKey: onboardingStepKey)
            navDirection = .back
            currentStep = 1
            phone = ""
            otpCode = ""
            fullName = ""
            errorMessage = nil
        }
    }
    
    // Keypad Logic
    func appendDigit(_ digit: String) {
        errorMessage = nil
        if currentStep == 1 {
            // Phone - Max 9 digits for Uzbekistan (excluding +998)
            if phone.count < 9 {
                phone.append(digit)
            }
        } else if currentStep == 2 {
            // OTP - Max 6 digits
            if otpCode.count < 6 {
                otpCode.append(digit)
                // Auto-submit if needed, but usually manual button
            }
        }
    }
    
    func removeDigit() {
        errorMessage = nil
        if currentStep == 1 {
            if !phone.isEmpty {
                phone.removeLast()
            }
        } else if currentStep == 2 {
            if !otpCode.isEmpty {
                otpCode.removeLast()
            }
        }
    }

    func setPhoneDigits(from rawValue: String) {
        errorMessage = nil
        phone = String(rawValue.filter(\.isNumber).prefix(9))
    }

    func setOTPCode(from rawValue: String) {
        errorMessage = nil
        otpCode = String(rawValue.filter(\.isNumber).prefix(6))
    }

    
    var formattedPhone: String {
        // Format: 90 123 45 67
        // Mask: XX XXX XX XX
        let digits = Array(phone)
        var formatted = ""
        
        for (index, digit) in digits.enumerated() {
            if index == 2 || index == 5 || index == 7 {
                formatted.append(" ")
            }
            formatted.append(digit)
        }
        
        return formatted
    }
    
    // MARK: - API Calls
    
    func requestOTP() async {
        guard phone.count == 9 else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let fullPhone = "998" + phone
            let body = ["phone": fullPhone]
            let _: OTPRequestResponse = try await apiClient.request(.requestOTP, method: "POST", body: body)
            
            isLoading = false
            Analytics.track("auth_otp_requested")
            
            // OTP Sent: Move to Step 2
            withAnimation {
                go(to: 2)
            }
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func verifyOTP(appState: AppState) async {
        guard otpCode.count == 6 else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let fullPhone = "998" + phone
            let body = ["phone": fullPhone, "code": otpCode]
            let response: LoginResponse = try await apiClient.request(.verifyOTP, method: "POST", body: body)
            
            isLoading = false

            tokenStore.saveToken(response.token)
            await MainActor.run {
                appState.currentUser = response.user
                appState.markOnboardingIncomplete(resumeStep: 3)
            }

            let hasName = response.user.firstName?.isEmpty == false || response.user.lastName?.isEmpty == false
            Analytics.track("auth_otp_verified", properties: ["has_name": hasName ? "true" : "false"])

            if hasName {
                fullName = response.user.fullName
                await MainActor.run {
                    appState.markOnboardingStep(4)
                }
                withAnimation {
                    go(to: 4)
                }
                return
            }

            withAnimation {
                go(to: 3)
            }
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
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
                appState.currentUser = response.data
                appState.markOnboardingStep(4)
            }
            Analytics.track("auth_profile_updated")
            withAnimation {
                go(to: 4)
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
                appState.currentUser = user
                appState.markOnboardingStep(4)
            }
            Analytics.track("auth_profile_skipped")
            withAnimation {
                go(to: 4)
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
            errorMessage = "Missing auth token. Please verify your phone again."
            return
        }

        do {
            let user: User
            if let cachedUser = appState.currentUser {
                user = cachedUser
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
