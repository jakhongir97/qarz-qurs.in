import Foundation
import SwiftUI

@MainActor
class HomeViewModel: ObservableObject {
    @Published var obligations: [Obligation] = []
    @Published var stats: HomeStats = HomeStats()

    struct HomeStats {
        var totalBalance: Int = 0
        var totalPay: Int = 0
        var totalReceive: Int = 0
    }

    func updateStats(currentUser: User?) {
        calculateStats(currentUser: currentUser)
        obligations = []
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
}
