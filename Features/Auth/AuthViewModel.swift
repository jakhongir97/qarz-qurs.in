
import Foundation
import SwiftUI

@MainActor
class AuthViewModel: ObservableObject {
    
    @Published var phone: String = ""
    @Published var otpCode: String = ""
    @Published var fullName: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    @Published var currentStep: Int = 1
    @Published private(set) var navDirection: AuthNavDirection = .forward

    func go(to step: Int) {
        navDirection = (step >= currentStep) ? .forward : .back
        currentStep = min(max(step, 1), 4)
    }

    func goNext() { go(to: currentStep + 1) }
    func goBack() { go(to: currentStep - 1) }
    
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
            let _: OTPRequestResponse = try await APIClient.shared.request(.requestOTP, method: "POST", body: body)
            
            isLoading = false
            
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
            let response: LoginResponse = try await APIClient.shared.request(.verifyOTP, method: "POST", body: body)
            
            isLoading = false

            TokenManager.shared.saveToken(response.token)
            await MainActor.run {
                appState.currentUser = response.user
            }

            if response.user.firstName?.isEmpty == false {
                fullName = response.user.fullName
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
            let user: User = try await APIClient.shared.request(.me)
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
        guard !fullName.isEmpty else { return }
        
        isLoading = true
        errorMessage = nil
        
        let components = fullName.split(separator: " ", maxSplits: 1)
        let firstName = String(components.first ?? "")
        let lastName = components.count > 1 ? String(components[1]) : ""
        
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await APIClient.shared.request(.updateName, method: "PUT", body: body)
            
            isLoading = false
            await MainActor.run {
                appState.currentUser = response.data
            }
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
            let user: User = try await APIClient.shared.request(.me)
            isLoading = false
            await MainActor.run {
                appState.currentUser = user
            }
            withAnimation {
                go(to: 4)
            }
        } catch {
            isLoading = false
            errorMessage = "error_fetch_user".localized
            print("Skip profile error: \(error)")
        }
    }

    func completeAuth(appState: AppState) async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        let token = TokenManager.shared.getToken() ?? ""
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
                user = try await APIClient.shared.request(.me)
            }

            isLoading = false
            appState.login(token: token, user: user)
        } catch {
            isLoading = false
            errorMessage = "failed_complete_signin".localized
            print("Complete auth error: \(error)")
        }
    }
}
