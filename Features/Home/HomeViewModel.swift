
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
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.fetchContacts() }
            group.addTask { await self.fetchObligations() }
        }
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
    
    func fetchObligations() async {
        isLoadingObligations = true
        do {
            let response: ObligationListResponse = try await APIClient.shared.request(.obligations)
            self.obligations = response.data
            isLoadingObligations = false
        } catch {
            isLoadingObligations = false
            print("Failed to fetch obligations: \(error)")
        }
    }
    
    private func calculateStats() {
        var balance: Double = 0
        var oweMeCount = 0
        var iOweCount = 0
        
        for obligation in obligations where obligation.status == .open {
            if let amount = Double(obligation.amount) {
                // If I'm the recipient, they owe me
                // If I'm the payer, I owe them
                // We'll need userId from AppState to determine this properly
                balance += amount
                oweMeCount += 1
            }
        }
        
        stats = HomeStats(
            totalBalance: balance,
            peopleOweMeCount: oweMeCount,
            iOweCount: iOweCount,
            recentTransactionsCount: obligations.count,
            pendingRequestsCount: obligations.filter { $0.status == .open }.count
        )
    }
}
