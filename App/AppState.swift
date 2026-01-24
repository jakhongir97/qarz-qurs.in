
import Foundation
import Swift
import Combine

class AppState: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var currentUser: User?
    
    init() {
        self.isLoggedIn = TokenManager.shared.isLoggedIn
        if isLoggedIn {
            fetchMe()
        }
    }
    
    func login(token: String, user: User) {
        TokenManager.shared.saveToken(token)
        DispatchQueue.main.async {
            self.currentUser = user
            self.isLoggedIn = true
        }
    }
    
    func logout() {
        TokenManager.shared.clearToken()
        DispatchQueue.main.async {
            self.currentUser = nil
            self.isLoggedIn = false
        }
    }
    
    func fetchMe() {
        Task {
            do {
                let user: User = try await APIClient.shared.request(.me)
                DispatchQueue.main.async {
                    self.currentUser = user
                }
            } catch {
                print("Failed to fetch user: \(error)")
                // If unauthorized, token might be invalid
                if case APIError.unauthorized = error {
                    logout()
                }
            }
        }
    }
}
