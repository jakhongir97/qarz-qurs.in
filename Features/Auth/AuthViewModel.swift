
import Foundation
import SwiftUI
import Combine

@MainActor
class AuthViewModel: ObservableObject {
    
    @Published var phone: String = ""
    @Published var otpCode: String = ""
    @Published var fullName: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var currentStep: Int = 1
    @Published var navigateToVerify: Bool = false
    @Published var navigateToProfile: Bool = false
    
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
    
    // Navigation
    func goBack() {
        withAnimation {
            if currentStep > 1 {
                currentStep -= 1
                // Clear data for current step
                if currentStep == 1 {
                    otpCode = ""
                } else if currentStep == 2 {
                    fullName = ""
                }
                errorMessage = nil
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
                currentStep = 2
                navigateToVerify = true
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
            
            // Check if user has name (first_name). If not, go to profile setup
            if response.user.firstName == nil || response.user.firstName?.isEmpty == true {
                // Save token so we are authenticated for profile update
                TokenManager.shared.saveToken(response.token)
                await MainActor.run {
                    appState.currentUser = response.user
                }
                
                withAnimation {
                    currentStep = 3
                    navigateToProfile = true
                }
            } else {
                // User already has a name, pre-populate and go to profile
                fullName = response.user.fullName
                TokenManager.shared.saveToken(response.token)
                await MainActor.run {
                    appState.currentUser = response.user
                }
                
                withAnimation {
                    currentStep = 3
                    navigateToProfile = true
                }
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
            await appState.login(token: TokenManager.shared.getToken() ?? "", user: response.data)
        } catch {
            isLoading = false
            errorMessage = "Failed to update profile"
            print("Profile update error: \(error)")
        }
    }
    
    func skipProfileSetup(appState: AppState) async {
        // Fetch user and log in without updating profile
        do {
            let user: User = try await APIClient.shared.request(.me)
            await appState.login(token: TokenManager.shared.getToken() ?? "", user: user)
        } catch {
            errorMessage = "Failed to fetch user data"
            print("Skip profile error: \(error)")
        }
    }
}
