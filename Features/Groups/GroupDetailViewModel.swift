
import Foundation
import Swift

@MainActor
class GroupDetailViewModel: ObservableObject {
    @Published var group: Group?
    @Published var members: [GroupMember] = []
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    
    init(groupId: Int) {
        self.groupId = groupId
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
            
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
}
