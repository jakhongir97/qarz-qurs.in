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
        var totalBalance: Double = 0
        var peopleOweMeCount: Int = 0
        var iOweCount: Int = 0
        var recentTransactionsCount: Int = 0
        var pendingRequestsCount: Int = 0
    }

    func loadData() async {
        await fetchContacts()
        calculateStats()
    }

    func fetchContacts() async {
        isLoadingContacts = true
        do {
            let response: ContactListResponse = try await APIClient.shared.request(.contacts)
            self.contacts = response.data
            isLoadingContacts = false
        } catch {
            isLoadingContacts = false
            print("Failed to fetch contacts: \(error)")
        }
    }

    private func calculateStats() {
        stats = HomeStats()
    }
}
