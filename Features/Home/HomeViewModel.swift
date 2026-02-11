import Foundation
import SwiftUI

@MainActor
class HomeViewModel: ObservableObject {
    @Published var contacts: [Contact] = []
    @Published var obligations: [Obligation] = []
    @Published var stats: HomeStats = HomeStats()
    @Published var isLoadingContacts = false
    @Published var isLoadingObligations = false
    @Published var errorMessage: String?

    struct HomeStats {
        var totalBalance: Int = 0
        var totalPay: Int = 0
        var totalReceive: Int = 0
    }

    func loadData() async {
        isLoadingContacts = true
        isLoadingObligations = true
        errorMessage = nil

        async let contactsResult = fetchContactsResult()
        async let meResult = fetchCurrentUserResult()

        let contacts = await contactsResult
        let me = await meResult

        var currentUser: User?
        var collectedErrors: [String] = []

        switch contacts {
        case .success(let items):
            self.contacts = items
        case .failure(let error):
            collectedErrors.append(readableMessage(for: error))
        }

        switch me {
        case .success(let user):
            currentUser = user
        case .failure(let error):
            collectedErrors.append(readableMessage(for: error))
        }

        calculateStats(currentUser: currentUser)
        obligations = []

        errorMessage = collectedErrors.first
        isLoadingContacts = false
        isLoadingObligations = false
    }

    private func fetchContactsResult() async -> Result<[Contact], Error> {
        do {
            let response: ContactListResponse = try await APIClient.shared.request(.contacts)
            return .success(response.data)
        } catch {
            return .failure(error)
        }
    }

    private func fetchCurrentUserResult() async -> Result<User, Error> {
        do {
            let user: User = try await APIClient.shared.request(.me)
            return .success(user)
        } catch {
            return .failure(error)
        }
    }

    private func calculateStats(currentUser: User?) {
        let totalPay = max(currentUser?.currentPay ?? 0, 0)
        let totalReceive = max(currentUser?.currentReceive ?? 0, 0)
        stats = HomeStats(
            totalBalance: totalReceive - totalPay,
            totalPay: totalPay,
            totalReceive: totalReceive
        )
    }

    private func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let message = apiError.errorDescription {
            return message
        }
        return error.localizedDescription
    }
}
