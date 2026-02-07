
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private static var cachedGroups: [AppGroup] = []
    private static var cacheTimestamp: Date?
    private static let cacheTTL: TimeInterval = 45

    init() {
        if !Self.cachedGroups.isEmpty {
            groups = Self.cachedGroups
            hasLoaded = true
        }
    }
    
    func fetchGroups(forceRefresh: Bool = false) async {
        if !forceRefresh,
           hasLoaded,
           let cacheTimestamp = Self.cacheTimestamp,
           Date().timeIntervalSince(cacheTimestamp) < Self.cacheTTL {
            return
        }

        isLoading = groups.isEmpty
        errorMessage = nil
        
        do {
            let response: GroupListResponse = try await APIClient.shared.request(.groups)
            self.groups = response.data
            self.hasLoaded = true
            Self.cachedGroups = response.data
            Self.cacheTimestamp = Date()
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
            self.hasLoaded = true
            Self.cachedGroups = self.groups
            Self.cacheTimestamp = Date()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}
