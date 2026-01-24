
import Foundation
import Swift

@MainActor
class AuthViewModel: ObservableObject {
    @Published var phone: String = ""
    @Published var otpCode: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var navigateToVerify: Bool = false
    
    // Request OTP
    func requestOTP() async {
        guard !phone.isEmpty else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let body = ["phone": phone] // Adjust keys if API differs
            let _: OTPRequestResponse = try await APIClient.shared.request(.requestOTP, method: "POST", body: body)
            isLoading = false
            navigateToVerify = true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    // Verify OTP
    func verifyOTP(appState: AppState) async {
        guard !otpCode.isEmpty else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let body = ["phone": phone, "code": otpCode]
            let response: LoginResponse = try await APIClient.shared.request(.verifyOTP, method: "POST", body: body)
            
            isLoading = false
            appState.login(token: response.token, user: response.user)
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
}
