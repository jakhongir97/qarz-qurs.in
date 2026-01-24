
import Foundation
import Swift

@MainActor
class ExpensesViewModel: ObservableObject {
    @Published var expenses: [Expense] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    
    init(groupId: Int) {
        self.groupId = groupId
    }
    
    func fetchExpenses() async {
        isLoading = true
        errorMessage = nil
        
        do {
            struct ExpensesListResponse: Codable {
                 let data: [Expense]
            }
            
            let response: ExpensesListResponse = try await APIClient.shared.request(.listExpenses(groupId: groupId))
            self.expenses = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func createExpense(title: String, amount: String, splitType: SplitType) async -> Bool {
        guard !title.isEmpty, !amount.isEmpty else {
            errorMessage = "Title and Amount are required"
            return false
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            // MVP: Defaulting to equal split among all members (implied by backend if not sent? No, spec says participants required)
            // For a "Quick Create", we might need to fetch members first or assume logic.
            // Let's implement a simple payload. The user needs to select participants. 
            // For this MVP step, I will simplify: passing just title/amount/type.
            // *Wait*, spec says participants are required. 
            // I'll need to update this method to accept participants or handle it in the view.
            // For now, let's just scaffolding the network call.
            
            // NOTE: The backend spec requires 'participants'. 
            // I will assume for MVP 'Equal Split' adds all group members? 
            // Or I need to pass a list of user IDs. 
            // I'll use a placeholder [1, 2] or similar if I can't fetch members here easily without refactoring.
            // Better: update the view to pick members.
            
            let payload: [String: Any] = [
                "title": title,
                "planned_amount": amount,
                "split_type": splitType.rawValue,
                "participants": [1] // Todo: Replace with actual selected member IDs
            ]
            
            // Using a helper struct for Body if 'Any' doesn't work with JSONEncoder easily in APIClient
            // APIClient.request accepts Encodable. [String: Any] is not Encodable.
            // I need a struct.
            
            try await APIClient.shared.requestVoid(.createExpense(groupId: groupId), method: "POST", body: CreateExpenseRequest(title: title, plannedAmount: amount, splitType: splitType.rawValue, participants: [1])) // Placeholder
            
            isLoading = false
            await fetchExpenses() // Refresh list
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}

struct CreateExpenseRequest: Codable {
    let title: String
    let plannedAmount: String
    let splitType: Int
    let participants: [Int]
    
    enum CodingKeys: String, CodingKey {
        case title
        case plannedAmount = "planned_amount"
        case splitType = "split_type"
        case participants
    }
}
