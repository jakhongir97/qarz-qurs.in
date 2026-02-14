
import Foundation
import SwiftUI

@MainActor
class UsersViewModel: ObservableObject {
    @Published var users: [User] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    func fetchUsers() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: UserListResponse = try await APIClient.shared.request(.users)
            users = response.data
            isLoading = false
        } catch {
            errorMessage = "error_load_users".localized
            isLoading = false
        }
    }
}
