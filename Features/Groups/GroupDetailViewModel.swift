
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
