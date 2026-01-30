
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    func fetchGroups() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: GroupListResponse = try await APIClient.shared.request(.groups)
            self.groups = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func createGroup(title: String, description: String?) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            let body: [String: String] = [
                "title": title,
                "description": description ?? ""
            ]
            let response: GroupResponse = try await APIClient.shared.request(.groups, method: "POST", body: body)
            self.groups.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}
