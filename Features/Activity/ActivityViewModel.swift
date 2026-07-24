import Foundation

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var obligations: [Obligation] = [] {
        didSet {
            sections = makeSections(from: obligations)
        }
    }
    @Published private(set) var itemByObligationID: [Int: MeBalanceItem] = [:]
    @Published private(set) var sections: [ActivitySection] = []
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?
    @Published var exportErrorMessage: String?
    @Published private(set) var pendingCashPaymentRequests: [CashPaymentRequest] = []
    @Published private(set) var cashRequestCounterpartyNames: [Int: String] = [:]
    @Published private(set) var cashPaymentRequestActionID: Int?
    @Published var cashPaymentErrorMessage: String?

    private let apiClient: APIClient
    private let balancesRepository: MeBalancesRepository
    private let pageSize = 20
    private let cashPaymentPageSize = 100
    // ponytail: 10,000 pending requests is a safety ceiling; switch to on-demand paging before raising it.
    private let cashPaymentMaxPages = 100
    private var payItems: [MeBalanceItem] = []
    private var receiveItems: [MeBalanceItem] = []
    private var isReconciling = false
    private var nextPageByType: [BalanceType: Int] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, 1) }
    )
    private var hasMoreByType: [BalanceType: Bool] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, true) }
    )

    struct ActivitySection: Identifiable {
        let id: String
        let date: Date
        let items: [Obligation]

        /// Resolved on read, not on fetch: a section whose title was localized
        /// when the page arrived keeps speaking the old language after the user
        /// switches it in Profile.
        var title: String {
            ActivitySectionTitleSupport.title(for: date)
        }
    }

    init(
        apiClient: APIClient = .shared,
        balancesRepository: MeBalancesRepository = .shared
    ) {
        self.apiClient = apiClient
        self.balancesRepository = balancesRepository
    }

    func fetchObligations(forceRefresh: Bool = false) async {
        // Guard against an in-flight loadMore too: resetPagination() must never run while a
        // page append is outstanding, or the resumed loadMore appends stale pages onto the
        // reset list and silently drops a page of rows.
        guard !isLoading, !isLoadingMore else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        resetPagination()
        let collectedErrors = await fetchNextPages(forceRefresh: forceRefresh)
        errorMessage = resolveLoadErrorMessage(from: collectedErrors)
    }

    /// Re-reads the pages already on screen without touching `isLoading` or the
    /// pagination cursors, so the timeline updates in place instead of being
    /// replaced by a loading card. Used after the quick-pay sheet closes, which
    /// happens on cancel as often as on a completed payment.
    func reconcileAfterQuickPay() async {
        guard !isLoading, !isLoadingMore, !isReconciling else { return }
        isReconciling = true
        defer { isReconciling = false }

        var refreshed: [BalanceType: [MeBalanceItem]] = [:]

        for type in BalanceType.allCases {
            let loadedPages = max((nextPageByType[type] ?? 1) - 1, 1)
            var items: [MeBalanceItem] = []

            for page in 1...loadedPages {
                let result = await fetchBalancesPageResult(
                    type: type,
                    page: page,
                    perPage: pageSize,
                    forceRefresh: true
                )
                // A silent reconcile must never blank the ledger: on failure
                // keep exactly what the reader is already looking at.
                guard case .success(let data) = result else { return }
                _ = PaginationSupport.appendUnique(data.items, to: &items)
            }

            refreshed[type] = items
        }

        payItems = refreshed[.pay] ?? payItems
        receiveItems = refreshed[.receive] ?? receiveItems
        let merged = ObligationProjectionSupport.makeObligations(
            payItems: payItems,
            receiveItems: receiveItems
        )
        obligations = merged.obligations
        itemByObligationID = merged.itemLookup
    }

    var hasMorePages: Bool {
        hasMoreByType.values.contains(true)
    }

    func loadNextPage() async {
        await loadMore()
    }

    /// A one-direction failure must never be silent: half the ledger missing
    /// misrepresents the user's financial position. Keep the loaded data on
    /// screen, but say which direction is incomplete.
    private func resolveLoadErrorMessage(from collectedErrors: [BalanceType: String]) -> String? {
        guard !collectedErrors.isEmpty else { return nil }
        guard !obligations.isEmpty else {
            return BalanceType.allCases.compactMap { collectedErrors[$0] }.first
        }
        return Self.partialLoadFailureMessage(failedTypes: Set(collectedErrors.keys))
    }

    private static func partialLoadFailureMessage(failedTypes: Set<BalanceType>) -> String {
        if failedTypes.contains(.pay), failedTypes.contains(.receive) {
            return "activity_partial_load_failed".localized
        }
        if failedTypes.contains(.pay) {
            return "activity_partial_pay_failed".localized
        }
        return "activity_partial_receive_failed".localized
    }

    func loadMoreIfNeeded(currentItemID: Int, lastVisibleItemID: Int?) async {
        guard let lastVisibleItemID, currentItemID == lastVisibleItemID else { return }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore else { return }
        guard hasMoreByType.values.contains(true) else { return }

        isLoadingMore = true
        defer { isLoadingMore = false }

        let previousCount = obligations.count
        let collectedErrors = await fetchNextPages(forceRefresh: false)
        if obligations.count == previousCount,
           let firstError = BalanceType.allCases.compactMap({ collectedErrors[$0] }).first {
            errorMessage = firstError
        } else if !collectedErrors.isEmpty {
            errorMessage = Self.partialLoadFailureMessage(failedTypes: Set(collectedErrors.keys))
        }
    }

    private func fetchNextPages(forceRefresh: Bool) async -> [BalanceType: String] {
        var collectedErrors: [BalanceType: String] = [:]

        for type in BalanceType.allCases {
            guard hasMoreByType[type] == true else { continue }

            let page = max(nextPageByType[type] ?? 1, 1)
            let result = await fetchBalancesPageResult(
                type: type,
                page: page,
                perPage: pageSize,
                forceRefresh: forceRefresh && page == 1
            )

            switch result {
            case .success(let data):
                applyPage(data, for: type, requestedPage: page)
            case .failure(let error):
                collectedErrors[type] = ErrorMessageResolver.readableMessage(for: error)
            }
        }

        let merged = ObligationProjectionSupport.makeObligations(
            payItems: payItems,
            receiveItems: receiveItems
        )
        obligations = merged.obligations
        itemByObligationID = merged.itemLookup
        return collectedErrors
    }

    private func applyPage(_ data: MeBalancesData, for type: BalanceType, requestedPage: Int) {
        let incomingItems = data.items
        let appendedCount: Int

        switch type {
        case .pay:
            if requestedPage == 1 {
                payItems = incomingItems
                appendedCount = incomingItems.count
            } else {
                appendedCount = PaginationSupport.appendUnique(incomingItems, to: &payItems)
            }
        case .receive:
            if requestedPage == 1 {
                receiveItems = incomingItems
                appendedCount = incomingItems.count
            } else {
                appendedCount = PaginationSupport.appendUnique(incomingItems, to: &receiveItems)
            }
        }

        let loadedCount: Int
        switch type {
        case .pay:
            loadedCount = payItems.count
        case .receive:
            loadedCount = receiveItems.count
        }

        var hasMore = PaginationSupport.resolveHasMoreForBalances(
            pagination: data.pagination,
            totalCount: data.itemsCount,
            fetchedCount: incomingItems.count,
            loadedCount: loadedCount,
            pageSize: pageSize
        )
        if requestedPage > 1, appendedCount == 0 {
            hasMore = false
        }

        hasMoreByType[type] = hasMore
        nextPageByType[type] = requestedPage + 1
    }

    private func resetPagination() {
        payItems = []
        receiveItems = []
        // `itemByObligationID` is rebuilt wholesale at the end of the fetch;
        // clearing it up front only strips Pay Now buttons and counterparty
        // lines off rows that are still on screen mid-refresh.
        for type in BalanceType.allCases {
            nextPageByType[type] = 1
            hasMoreByType[type] = true
        }
    }

    private func fetchBalancesPageResult(
        type: BalanceType,
        page: Int,
        perPage: Int,
        forceRefresh: Bool
    ) async -> Result<MeBalancesData, Error> {
        do {
            let response: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(type: type, page: page, perPage: perPage)
            )
            return .success(response.data)
        } catch {
            if !forceRefresh, page == 1 {
                return await balancesRepository.fetch(
                    type: type,
                    forceRefresh: false,
                    page: page,
                    perPage: perPage
                )
            }
            return .failure(error)
        }
    }

    func item(for obligationID: Int) -> MeBalanceItem? {
        itemByObligationID[obligationID]
    }

    func refreshPendingCashPaymentRequests(currentUserId: Int? = nil) async {
        cashPaymentErrorMessage = nil

        do {
            pendingCashPaymentRequests = try await PaginationSupport.collectAllPages(
                pageSize: cashPaymentPageSize,
                maxPages: cashPaymentMaxPages
            ) { page, perPage in
                let response: FlexibleListPayload<CashPaymentRequest> = try await apiClient.request(
                    .meCashPaymentRequests(page: page, perPage: perPage)
                )
                return PaginationSupport.Page(
                    items: response.items,
                    pagination: response.pagination
                )
            }
            await resolveCashRequestCounterparties(currentUserId: currentUserId)
        } catch {
            cashPaymentErrorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }

    /// Confirming cash is trust-critical: the row must say who handed it over.
    /// The payload only carries payer/receiver IDs, so resolve display names
    /// through the pair/group scope. Best-effort — a lookup failure just leaves
    /// the generic row title, never an error state.
    private func resolveCashRequestCounterparties(currentUserId: Int?) async {
        guard let currentUserId else {
            cashRequestCounterpartyNames = [:]
            return
        }

        var resolved: [Int: String] = [:]
        var groupMembersByGroupID: [Int: [GroupMember]] = [:]

        for request in pendingCashPaymentRequests {
            guard let counterpartyId = Self.counterpartyId(for: request, currentUserId: currentUserId),
                  let scopeType = request.scopeType,
                  let scopeId = request.scopeId else {
                continue
            }

            switch scopeType {
            case .pair:
                if case .success(let pair) = await PairSnapshotRepository.shared.fetchPair(id: scopeId) {
                    let name = pair.users?.first(where: { $0.id == counterpartyId })?.fullName
                        ?? pair.other?.fullName
                    if let name = Self.normalizedName(name) {
                        resolved[request.id] = name
                    }
                }
            case .group:
                let members: [GroupMember]
                if let cached = groupMembersByGroupID[scopeId] {
                    members = cached
                } else {
                    let response: GroupMemberListResponse? = try? await apiClient.request(
                        .groupMembers(groupId: scopeId)
                    )
                    members = response?.data ?? []
                    groupMembersByGroupID[scopeId] = members
                }
                if let member = members.first(where: { $0.userId == counterpartyId }),
                   let name = Self.normalizedName(member.resolvedFullName) {
                    resolved[request.id] = name
                }
            }
        }

        cashRequestCounterpartyNames = resolved
    }

    private static func counterpartyId(
        for request: CashPaymentRequest,
        currentUserId: Int
    ) -> Int? {
        if request.payerId == currentUserId { return request.receiverId }
        if request.receiverId == currentUserId { return request.payerId }
        return nil
    }

    private static func normalizedName(_ raw: String?) -> String? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    func performCashPaymentRequestAction(
        _ action: CashPaymentRequestUserAction,
        requestID: Int,
        currentUserId: Int?
    ) async -> Bool {
        guard cashPaymentRequestActionID == nil, !isLoading else { return false }
        guard let request = pendingCashPaymentRequests.first(where: { $0.id == requestID }),
              CashPaymentRequestActionSupport.availableActions(
                  for: request,
                  currentUserId: currentUserId
              ).contains(action) else {
            cashPaymentErrorMessage = "cash_request_action_unavailable".localized
            return false
        }

        cashPaymentRequestActionID = requestID
        cashPaymentErrorMessage = nil
        defer { cashPaymentRequestActionID = nil }

        let endpoint: APIEndpoints.Path
        switch action {
        case .confirm:
            endpoint = .confirmCashPaymentRequest(id: requestID)
        case .dispute:
            endpoint = .disputeCashPaymentRequest(id: requestID)
        case .cancel:
            endpoint = .cancelCashPaymentRequest(id: requestID)
        }

        do {
            let response: CashPaymentRequestResponse = try await apiClient.request(endpoint, method: "POST")
            guard response.data.id == requestID else { throw APIError.decodingError }
            pendingCashPaymentRequests.removeAll { $0.id == requestID }
            Analytics.track("cash_payment_request_updated")
            AppHaptics.success()
            return true
        } catch {
            cashPaymentErrorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("cash_payment_request_update_failed")
            AppHaptics.error()
            return false
        }
    }

    func exportActivity(
        contextType: ActivityExportContextType? = nil,
        contextId: Int? = nil,
        dateFrom: String? = nil,
        dateTo: String? = nil
    ) async -> URL? {
        exportErrorMessage = nil

        do {
            let data = try await apiClient.requestData(
                .activityExportCSV(
                    contextType: contextType,
                    contextId: contextId,
                    dateFrom: dateFrom,
                    dateTo: dateTo
                )
            )
            guard !data.isEmpty else {
                exportErrorMessage = "activity_export_empty".localized
                return nil
            }

            let timestamp = Self.exportFileTimestampFormatter.string(from: Date())
            let fileName = "activity-export-\(timestamp).csv"
            let destinationURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
            try data.write(to: destinationURL, options: .atomic)
            Analytics.track("activity_exported", properties: ["export_format": "csv"])
            return destinationURL
        } catch {
            exportErrorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("activity_export_failed", properties: ["export_format": "csv"])
            return nil
        }
    }

    private func makeSections(from obligations: [Obligation]) -> [ActivitySection] {
        let calendar = Calendar.current
        var grouped: [Date: [(obligation: Obligation, createdAt: Date)]] = [:]

        for obligation in obligations {
            let createdAt = DateParser.parse(obligation.createdAt) ?? .distantPast
            let day = createdAt == .distantPast ? .distantPast : calendar.startOfDay(for: createdAt)
            grouped[day, default: []].append((obligation: obligation, createdAt: createdAt))
        }

        return grouped.map { day, pairs in
            let sortedItems = pairs
                .sorted { $0.createdAt > $1.createdAt }
                .map(\.obligation)

            return ActivitySection(
                id: "\(day.timeIntervalSince1970)",
                date: day,
                items: sortedItems
            )
        }
        .sorted { $0.date > $1.date }
    }

    private static let exportFileTimestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()
}

#if DEBUG
extension ActivityViewModel {
    func applyDebugSnapshot(
        obligations: [Obligation],
        itemLookup: [Int: MeBalanceItem] = [:],
        pendingCashPaymentRequests: [CashPaymentRequest] = [],
        cashRequestCounterpartyNames: [Int: String] = [:],
        isLoading: Bool = false,
        isLoadingMore: Bool = false,
        errorMessage: String? = nil,
        exportErrorMessage: String? = nil
    ) {
        self.obligations = obligations
        self.itemByObligationID = itemLookup
        self.sections = makeSections(from: obligations)
        self.pendingCashPaymentRequests = pendingCashPaymentRequests
        self.cashRequestCounterpartyNames = cashRequestCounterpartyNames
        self.isLoading = isLoading
        self.isLoadingMore = isLoadingMore
        self.errorMessage = errorMessage
        self.exportErrorMessage = exportErrorMessage
    }
}
#endif
