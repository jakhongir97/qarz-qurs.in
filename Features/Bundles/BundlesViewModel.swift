import Foundation

@MainActor
class BundlesViewModel: ObservableObject {
    @Published var bundles: [ExpenseBundle] = []
    @Published var selectedBundle: ExpenseBundle?
    @Published var bundleObligations: [ObligationSnapshot] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// Why the bundle's obligations could not be loaded, kept apart from
    /// `errorMessage`.
    ///
    /// The two failures are not interchangeable: a failed *bundle* fetch means
    /// the screen has nothing to draw and `BundleDetailUnavailableState` owns the
    /// diagnosis, while a failed *obligations* fetch leaves a perfectly good
    /// bundle on screen whose money rows are simply unknown. Sharing one field
    /// meant the obligations call cleared (and then overwrote) the bundle
    /// diagnosis the unavailable state was about to show.
    @Published var obligationsError: String?
    /// Wire field names the server's content filter refused on the last write.
    ///
    /// A bundle carries both a name (`title`) and a description (`note`), and the
    /// refusal arrives only as `errors.<field>[0] == "moderation.objectionable_content"`
    /// with no top-level `code` (handoff §0.3 S5) — so without the field map the
    /// form can only say "check the details" about two fields at once.
    @Published var objectionableFields: Set<String> = []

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
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func createBundle(title: String, note: String?) async -> ExpenseBundle? {
        isLoading = true
        errorMessage = nil
        objectionableFields = []
        do {
            let requestBody = CreateBundleRequest(title: title, note: note ?? "")
            let response: BundleResponse = try await apiClient.request(.createBundle(groupId: groupId), method: "POST", body: requestBody)
            self.bundles.insert(response.data, at: 0)
            isLoading = false
            return response.data
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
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
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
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
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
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

    // The bundle-items endpoint refuses ineligible expenses with a typed
    // `APIErrorPayload` carrying a machine `code`; `ExpenseBundleConflict` maps the
    // two 409s that have distinct remedies, and `ErrorMessageResolver` already has
    // a localized line for every other `expense_bundle.*` code.
    //
    // This used to substring-match the server's English prose, which meant one
    // rewording — or a deployment answering in the user's own language — collapsed
    // every conflict into the generic "some expenses can't be attached" line.
    private static func readableAddItemsMessage(for error: Error) -> String {
        if let conflict = ExpenseBundleConflict(error: error) {
            return conflict.message
        }
        return ErrorMessageResolver.readableMessage(for: error)
    }

    /// Loads the bundle's obligations, reporting failure through
    /// `obligationsError` only.
    ///
    /// It deliberately does not touch `errorMessage`: this call always runs
    /// *after* `fetchBundleDetails`, so clearing the shared field here wiped the
    /// bundle-fetch diagnosis, and writing to it here put an obligations failure
    /// in front of a screen whose bundle loaded fine. Leaving the obligation set
    /// unknown is also not the same fact as an empty one — the caller must not
    /// tell the payer there is nothing to pay — so callers thread
    /// `obligationsError != nil` into `BundleDetailSnapshot.make`.
    func fetchBundleObligations(bundleId: Int) async {
        isLoading = true
        obligationsError = nil
        do {
            let response: APIResponse<[ObligationSnapshot]> = try await apiClient.request(.bundleObligations(groupId: groupId, bundleId: bundleId))
            self.bundleObligations = response.data
            isLoading = false
        } catch {
            isLoading = false
            // Rows already loaded are kept rather than cleared: they are real
            // server data, and dropping them would take away the payer's Pay step
            // over a transient refresh failure. The banner states that the set may
            // be out of date; that is a weaker claim than showing nothing.
            obligationsError = ErrorMessageResolver.visibleMessage(for: error)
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
        errorMessage: String? = nil,
        obligationsError: String? = nil
    ) {
        self.bundles = bundles
        self.selectedBundle = selectedBundle
        self.bundleObligations = bundleObligations
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.obligationsError = obligationsError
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
