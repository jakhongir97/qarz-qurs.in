
import Foundation

@MainActor
class BundlesViewModel: ObservableObject {
    @Published var bundles: [ExpenseBundle] = []
    @Published var selectedBundle: ExpenseBundle?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    
    init(groupId: Int) {
        self.groupId = groupId
    }
    
    func fetchBundles() async {
        isLoading = true
        errorMessage = nil
        do {
            let response: BundleListResponse = try await APIClient.shared.request(.listBundles(groupId: groupId))
            self.bundles = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func createBundle(title: String, note: String?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let requestBody = CreateBundleRequest(title: title, note: note ?? "")
            let response: BundleResponse = try await APIClient.shared.request(.createBundle(groupId: groupId), method: "POST", body: requestBody)
            self.bundles.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

struct CreateBundleRequest: Codable {
    let title: String
    let note: String
}
    
    func fetchBundleDetails(bundleId: Int) async {
        isLoading = true
        do {
            let response: BundleResponse = try await APIClient.shared.request(.bundle(groupId: groupId, bundleId: bundleId))
            self.selectedBundle = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
}
