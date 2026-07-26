
import Foundation
import SwiftUI

@MainActor
class UsersViewModel: ObservableObject {
    @Published var users: [User] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`. The sentence is deliberately a
    /// fixed one ("could not load people"), so it is the only thing left that can
    /// tell a screen what contract §1 allows next: no Retry on a 403, a countdown
    /// on a 429 instead of a button that only earns a second refusal.
    @Published private(set) var errorPayload: APIErrorPayload?
    private let apiClient: APIClient

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }
    
    func fetchUsers() async {
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            let response: UserListResponse = try await apiClient.request(.users)
            users = response.data
            isLoading = false
        } catch {
            errorMessage = "error_load_users".localized
            errorPayload = APIErrorPayload.from(error)
            isLoading = false
        }
    }
}
