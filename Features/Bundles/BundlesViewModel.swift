import Foundation

@MainActor
class BundlesViewModel: ObservableObject {
    @Published var bundles: [ExpenseBundle] = []
    @Published var selectedBundle: ExpenseBundle?
    @Published var bundleObligations: [ObligationSnapshot] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let groupId: Int
    private let apiClient: APIClient

    init(groupId: Int, apiClient: APIClient = .shared) {
        self.groupId = groupId
        self.apiClient = apiClient
    }

    func fetchBundles() async {
        isLoading = true
        errorMessage = nil
        do {
            let response: BundleListResponse = try await apiClient.request(.listBundles(groupId: groupId))
            self.bundles = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }

    func createBundle(title: String, note: String?) async -> ExpenseBundle? {
        isLoading = true
        errorMessage = nil
        do {
            let requestBody = CreateBundleRequest(title: title, note: note ?? "")
            let response: BundleResponse = try await apiClient.request(.createBundle(groupId: groupId), method: "POST", body: requestBody)
            self.bundles.insert(response.data, at: 0)
            isLoading = false
            return response.data
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return nil
        }
    }

    func fetchBundleDetails(bundleId: Int) async {
        isLoading = true
        errorMessage = nil
        do {
            let response: BundleResponse = try await apiClient.request(.bundle(groupId: groupId, bundleId: bundleId))
            self.selectedBundle = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }

    func finalizeBundle(bundleId: Int) async -> Bool {
        isLoading = true
        // Every request clears the previous diagnosis, otherwise a stale error
        // from one screen greets the user on the next one.
        errorMessage = nil
        do {
            try await apiClient.requestVoid(.finalizeBundle(groupId: groupId, bundleId: bundleId), method: "POST")
            await fetchBundleDetails(bundleId: bundleId)
            await fetchBundleObligations(bundleId: bundleId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func addBundleItems(bundleId: Int, expenseIds: [Int]) async -> Bool {
        guard !expenseIds.isEmpty else {
            errorMessage = "select_one_expense".localized
            return false
        }

        isLoading = true
        errorMessage = nil
        do {
            let request = AddBundleItemsRequest(expenseIds: expenseIds)
            try await apiClient.requestVoid(.bundleItems(groupId: groupId, bundleId: bundleId), method: "POST", body: request)
            await fetchBundleDetails(bundleId: bundleId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = Self.readableAddItemsMessage(for: error)
            return false
        }
    }

    // The bundle-items endpoint rejects ineligible expenses with raw
    // `expense_bundle.*` keys / English sentences; surface those in the
    // user's language instead of the server's.
    private static func readableAddItemsMessage(for error: Error) -> String {
        let message = ErrorMessageResolver.readableMessage(for: error)
        let normalized = message.lowercased()
        if normalized.contains("expense_bundle.") || normalized.contains("added to a bundle") {
            return "bundle_add_items_ineligible_error".localized
        }
        return message
    }

    func fetchBundleObligations(bundleId: Int) async {
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<[ObligationSnapshot]> = try await apiClient.request(.bundleObligations(groupId: groupId, bundleId: bundleId))
            self.bundleObligations = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }
}

#if DEBUG
extension BundlesViewModel {
    func applyDebugSnapshot(
        bundles: [ExpenseBundle] = [],
        selectedBundle: ExpenseBundle? = nil,
        bundleObligations: [ObligationSnapshot] = [],
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.bundles = bundles
        self.selectedBundle = selectedBundle
        self.bundleObligations = bundleObligations
        self.isLoading = isLoading
        self.errorMessage = errorMessage
    }
}
#endif

struct CreateBundleRequest: Codable {
    let title: String
    let note: String
}

private struct AddBundleItemsRequest: Codable {
    let expenseIds: [Int]

    enum CodingKeys: String, CodingKey {
        case expenseIds = "expense_ids"
    }
}
