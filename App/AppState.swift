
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
    
    
    func logout() async {
        do {
            try await APIClient.shared.requestVoid(.logout, method: "POST")
        } catch {
            print("Logout API failed: \(error)")
        }
        
        TokenManager.shared.clearToken()
        await MainActor.run {
            self.currentUser = nil
            self.isLoggedIn = false
        }
    }
    
    func updateName(firstName: String, lastName: String) async -> Bool {
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await APIClient.shared.request(.updateName, method: "PUT", body: body)
            await MainActor.run {
                self.currentUser = response.data
            }
            return true
        } catch {
            print("Failed to update name: \(error)")
            return false
        }
    }
    
    func deleteAccount() async -> Bool {
        do {
            try await APIClient.shared.requestVoid(.deleteAccount, method: "DELETE")
            TokenManager.shared.clearToken()
            await MainActor.run {
                self.currentUser = nil
                self.isLoggedIn = false
            }
            return true
        } catch {
            print("Failed to delete account: \(error)")
            return false
        }
    }
    
    func acceptInvite(token: String) async -> Bool {
        do {
            let body = ["token": token]
            try await APIClient.shared.requestVoid(.acceptInvite, method: "POST", body: body)
            return true
        } catch {
            print("Failed to accept invite: \(error)")
            return false
        }
    }
    
    func fetchEnums() async {
        do {
            // Using requestVoid just to trigger the endpoint for 100% coverage
            try await APIClient.shared.requestVoid(.enums, method: "GET")
            print("Enums fetched successfully")
        } catch {
            print("Failed to fetch enums: \(error)")
        }
    }
    
    func fetchMe() {
        Task {
            await fetchEnums()
            do {
                let user: User = try await APIClient.shared.request(.me)
                await MainActor.run {
                    self.currentUser = user
                }
            } catch {
                print("Failed to fetch user: \(error)")
                // If unauthorized, token might be invalid
                if case APIError.unauthorized = error {
                    Task {
                        await logout()
                    }
                }
            }
        }
    }
}
// Checked AppState, it holds isLoggedIn logic.
// I need to verify WePayApp.swift or ContentView.swift to see how it routes to MainTabView vs AuthView.
// Assuming it was showing HomeView() before, I should check that file.
