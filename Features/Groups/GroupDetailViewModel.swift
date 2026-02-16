
import Foundation
import Swift
import Combine

@MainActor
class GroupDetailViewModel: ObservableObject {
    @Published var group: AppGroup?
    @Published var members: [GroupMember] = []
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var bundles: [ExpenseBundle] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    private var realtimeScopeUpdatedCancellable: AnyCancellable?
    
    init(groupId: Int) {
        self.groupId = groupId
        observeRealtimeScopeUpdates()
    }
    
    func addMembers(userIds: [Int]) async -> Bool {
        isLoading = true
        
        do {
            let body = ["user_ids": userIds]
            try await APIClient.shared.requestVoid(.addGroupMembers(groupId: groupId), method: "POST", body: body)
            await fetchGroupDetails()
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }
    
    func leaveGroup() async -> Bool {
        isLoading = true
        
        do {
            try await APIClient.shared.requestVoid(.leaveGroup(groupId: groupId), method: "POST")
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }

    func archiveGroup() async -> Bool {
        isLoading = true

        do {
            try await APIClient.shared.requestVoid(.archiveGroup(groupId: groupId), method: "POST")
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }
    
    
    func fetchGroupDetails() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Fetch group info
            let groupResponse: GroupResponse = try await APIClient.shared.request(.group(id: groupId))
            self.group = groupResponse.data
            
            // Fetch members
            let membersResponse: GroupMemberListResponse = try await APIClient.shared.request(.groupMembers(groupId: groupId))
            self.members = membersResponse.data
            
            // Fetch expenses
            await fetchExpenses()
            
            // Fetch debts
            await fetchDebts()
            
            // Fetch bundles
            await fetchBundles()
            
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchExpenses() async {
        do {
            let response: ExpenseListResponse = try await APIClient.shared.request(.listExpenses(groupId: groupId))
            self.expenses = response.data
        } catch {
            print("Failed to fetch expenses: \(error)")
        }
    }
    
    func fetchDebts() async {
        do {
            let response: DebtListResponse = try await APIClient.shared.request(.listDebts(groupId: groupId))
            self.debts = response.data
        } catch {
            print("Failed to fetch debts: \(error)")
        }
    }
    
    func fetchBundles() async {
        do {
            let response: BundleListResponse = try await APIClient.shared.request(.listBundles(groupId: groupId))
            self.bundles = response.data
        } catch {
            print("Failed to fetch bundles: \(error)")
        }
    }

    private func observeRealtimeScopeUpdates() {
        let groupId = self.groupId

        realtimeScopeUpdatedCancellable = NotificationCenter.default
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { event in
                event.scopeType == .group && event.scopeId == groupId
            }
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.fetchGroupDetails()
                }
            }
    }
}
