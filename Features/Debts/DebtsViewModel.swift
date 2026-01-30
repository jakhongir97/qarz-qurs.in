
import Foundation
import Swift

@MainActor
class DebtsViewModel: ObservableObject {
    @Published var debts: [Debt] = []
    @Published var selectedDebt: Debt?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    
    init(groupId: Int) {
        self.groupId = groupId
    }
    
    func fetchDebts() async {
        isLoading = true
        errorMessage = nil
        do {
            let response: DebtListResponse = try await APIClient.shared.request(.listDebts(groupId: groupId))
            self.debts = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchDebtDetails(debtId: Int) async {
        isLoading = true
        do {
            let response: DebtResponse = try await APIClient.shared.request(.debtDetails(groupId: groupId, debtId: debtId))
            self.selectedDebt = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func createDebt(title: String, amount: String, borrowerId: Int, lenderIds: [Int]) async -> Bool {
        guard !title.isEmpty, !amount.isEmpty, !lenderIds.isEmpty else {
            errorMessage = "Title, Amount, and at least one lender are required"
            return false
        }
        
        isLoading = true
        do {
            // Create equal split participants from lenderIds
            let splitAmount = Int(amount) ?? 0
            let perPersonAmount = splitAmount / lenderIds.count
            
            let participants = lenderIds.map { userId in
                Participation(userId: userId, plannedAmount: String(perPersonAmount))
            }
            
            try await APIClient.shared.requestVoid(
                .createDebt(groupId: groupId), 
                method: "POST", 
                body: CreateDebtRequest(
                    title: title, 
                    note: "Created from app", 
                    borrowerId: borrowerId, 
                    mode: 2, 
                    splitType: 2, 
                    participants: participants
                )
            )

            isLoading = false
            await fetchDebts()
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
    
    func contribute(debtId: Int, amount: Double) async -> Bool {
        isLoading = true
        do {
            let request = AmountRequest(amount: amount)
            try await APIClient.shared.requestVoid(.contribute(groupId: groupId, debtId: debtId), method: "POST", body: request)
            await fetchDebtDetails(debtId: debtId) // Refresh
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
    
    func finalizeFunding(debtId: Int) async -> Bool {
        isLoading = true
        do {
            try await APIClient.shared.requestVoid(.finalizeFunding(groupId: groupId, debtId: debtId), method: "POST", body: EmptyRequest())
            await fetchDebtDetails(debtId: debtId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
    
    func repay(debtId: Int, amount: Double) async -> Bool {
        isLoading = true
        do {
            let request = AmountRequest(amount: amount)
            try await APIClient.shared.requestVoid(.repay(groupId: groupId, debtId: debtId), method: "POST", body: request)
            await fetchDebtDetails(debtId: debtId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}

struct AmountRequest: Codable {
    let amount: Double
}

struct EmptyRequest: Codable {}

// Keeping the request structs
struct CreateDebtRequest: Codable {
    let title: String
    let note: String
    let borrowerId: Int
    let mode: Int
    let splitType: Int
    let participants: [Participation]
    
    enum CodingKeys: String, CodingKey {
        case title, note, participants, mode
        case borrowerId = "borrower_id"
        case splitType = "split_type"
    }
}

struct Participation: Codable {
    let userId: Int
    let plannedAmount: String
    
    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
    }
}
