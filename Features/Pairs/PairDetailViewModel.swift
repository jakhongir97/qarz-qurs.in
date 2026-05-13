import Foundation

@MainActor
class PairDetailViewModel: ObservableObject {
    @Published var pair: Pair?
    @Published var historyItems: [PairHistoryItem] = []
    @Published var historyPagination: PairHistoryPagination?
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var borrowRequests: [BorrowRequest] = []
    @Published var dueSummary: PairDueSummary?
    @Published var latestConsolidationProposal: ConsolidationProposal?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let pairId: Int
    private var realtimeObserver: RealtimeScopeObserver?
    private let refreshGate = RealtimeRefreshGate()
    let realtimeRefreshDebounceNanoseconds: UInt64
    var onRealtimeRefreshOverride: ((ScopeUpdatedEvent) async -> Void)?
    private let apiClient: APIClient
    private let pageSize = 40
    private let historyPageSize = 50
    private let maxPages = 20

    init(
        pairId: Int,
        apiClient: APIClient = .shared,
        realtimeRefreshDebounceNanoseconds: UInt64 = 300_000_000
    ) {
        self.pairId = pairId
        self.apiClient = apiClient
        self.realtimeRefreshDebounceNanoseconds = realtimeRefreshDebounceNanoseconds
        self.realtimeObserver = RealtimeScopeObserver(
            scopeType: .pair,
            scopeId: pairId,
            debounceNanoseconds: realtimeRefreshDebounceNanoseconds
        ) { [weak self] event in
            await self?.handleRealtimeEvent(event)
        }
    }

    deinit {
        realtimeObserver = nil
    }

    func fetchPairDetails() async {
        await refreshGate.run(
            onStart: {
                isLoading = true
                errorMessage = nil
            },
            onFinish: {
                isLoading = false
            }
        ) {
            do {
                try await self.refreshPairHistorySnapshot()
                errorMessage = nil
                return
            } catch {
                historyItems = []
                historyPagination = nil
#if DEBUG
                print("Pair history endpoint failed, falling back to legacy pair lists: \(error)")
#endif
            }

            await fetchLegacyPairDetails()
        }
    }

    private func fetchLegacyPairDetails() async {
        async let pairResult: Result<PairEnvelope, Error> = requestResult {
            try await self.apiClient.request(.pair(id: self.pairId))
        }
        async let expensesResult: Result<[Expense], Error> = requestResult {
            try await self.fetchAllPairExpenses()
        }
        async let debtsResult: Result<[Debt], Error> = requestResult {
            try await self.fetchAllPairDebts()
        }
        async let borrowRequestsResult: Result<[BorrowRequest], Error> = requestResult {
            try await self.fetchAllBorrowRequests()
        }
        async let dueResult: Result<APIResponse<PairDueSummary>, Error> = requestResult {
            try await self.apiClient.request(.pairDue(pairId: self.pairId))
        }

        var collectedErrors: [String] = []

        switch await pairResult {
        case .success(let pairEnvelope):
            pair = pairEnvelope.pair
        case .failure(let error):
            collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
        }

        switch await expensesResult {
        case .success(let fetchedExpenses):
            expenses = fetchedExpenses
        case .failure(let error):
            collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
        }

        switch await debtsResult {
        case .success(let fetchedDebts):
            debts = fetchedDebts
        case .failure(let error):
            collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
        }

        switch await borrowRequestsResult {
        case .success(let fetchedBorrowRequests):
            borrowRequests = fetchedBorrowRequests
        case .failure(let error):
#if DEBUG
            print("Failed to fetch pair borrow requests, keeping current snapshot: \(error)")
#endif
            break
        }

        switch await dueResult {
        case .success(let dueEnvelope):
            dueSummary = dueEnvelope.data
        case .failure(let error):
            collectedErrors.append(ErrorMessageResolver.readableMessage(for: error))
        }

        errorMessage = collectedErrors.first
    }

    private func handleRealtimeEvent(_ event: ScopeUpdatedEvent) async {
        if let onRealtimeRefreshOverride {
            await onRealtimeRefreshOverride(event)
            return
        }
        await refreshForRealtimeEvent(event)
    }

    private func refreshForRealtimeEvent(_ event: ScopeUpdatedEvent) async {
        switch Self.refreshPlan(for: event.entityType) {
        case .partial(let segments):
            await refreshRealtimeSegments(segments)
        case .fullReload:
            await fetchPairDetails()
        }
    }

    private func refreshRealtimeSegments(_ segments: Set<RealtimeRefreshSegment>) async {
        do {
            try await refreshPairHistorySnapshot()
            return
        } catch {
#if DEBUG
            print("Failed to refresh pair history after realtime event: \(error)")
#endif
        }

        let pairSnapshotTask: Task<Bool, Never>? = segments.contains(.scopeSnapshot)
            ? Task { [weak self] in
                guard let self else { return false }
                return await self.refreshPairSnapshot()
            }
            : nil

        await withTaskGroup(of: Void.self) { group in
            if segments.contains(.expenses) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    _ = await self.refreshExpensesSnapshot()
                }
            }
            if segments.contains(.debts) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    _ = await self.refreshDebtsSnapshot()
                }
            }
            if segments.contains(.scopeSnapshot) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    _ = await self.refreshBorrowRequestsSnapshot()
                }
            }
            if segments.contains(.dueSummary) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    _ = await self.refreshDueSummarySnapshot()
                }
            }
        }

        if let pairSnapshotTask {
            _ = await pairSnapshotTask.value
        }
    }

    private func refreshPairSnapshot() async -> Bool {
        do {
            let pairEnvelope: PairEnvelope = try await apiClient.request(.pair(id: pairId))
            pair = pairEnvelope.pair
            return true
        } catch {
            print("Failed to refresh pair snapshot: \(error)")
            return false
        }
    }

    private func refreshExpensesSnapshot() async -> Bool {
        do {
            expenses = try await fetchAllPairExpenses()
            return true
        } catch {
            print("Failed to refresh pair expenses: \(error)")
            return false
        }
    }

    private func refreshDebtsSnapshot() async -> Bool {
        do {
            debts = try await fetchAllPairDebts()
            return true
        } catch {
            print("Failed to refresh pair debts: \(error)")
            return false
        }
    }

    private func refreshBorrowRequestsSnapshot() async -> Bool {
        if !historyItems.isEmpty {
            do {
                try await refreshPairHistorySnapshot()
                return true
            } catch {
#if DEBUG
                print("Failed to refresh pair history for borrow requests: \(error)")
#endif
            }
        }

        do {
            borrowRequests = try await fetchAllBorrowRequests()
            return true
        } catch {
            print("Failed to refresh pair borrow requests: \(error)")
            return false
        }
    }

    private func refreshDueSummarySnapshot() async -> Bool {
        do {
            let dueEnvelope: APIResponse<PairDueSummary> = try await apiClient.request(.pairDue(pairId: pairId))
            dueSummary = dueEnvelope.data
            return true
        } catch {
            print("Failed to refresh pair due summary: \(error)")
            return false
        }
    }

    typealias RealtimeRefreshPlan = RealtimeDetailRefreshPlan

    static func refreshPlan(for rawEntityType: String?) -> RealtimeRefreshPlan {
        RealtimeRefreshSupport.detailRefreshPlan(
            for: .pair,
            rawEntityType: rawEntityType
        )
    }

    private func requestResult<T>(
        _ operation: @escaping () async throws -> T
    ) async -> Result<T, Error> {
        do {
            return .success(try await operation())
        } catch {
            return .failure(error)
        }
    }

    @discardableResult
    private func refreshPairHistorySnapshot() async throws -> Bool {
        let response: PairHistoryResponse = try await apiClient.request(
            .pairHistory(pairId: pairId, cursor: nil, limit: historyPageSize)
        )
        let nextHistoryItems = response.data
        let nextBorrowRequests = await fetchBorrowRequestsSnapshot(
            for: nextHistoryItems,
            preserving: borrowRequests
        )

        if let responsePair = response.pair {
            pair = responsePair
        } else if pair == nil {
            _ = await refreshPairSnapshot()
        }
        if let responseDue = response.due {
            dueSummary = responseDue
        } else if dueSummary == nil {
            _ = await refreshDueSummarySnapshot()
        }
        historyItems = nextHistoryItems
        historyPagination = response.pagination
        expenses = []
        debts = []
        borrowRequests = nextBorrowRequests
        return true
    }

    private func fetchBorrowRequestsSnapshot(
        for historyItems: [PairHistoryItem],
        preserving existingRequests: [BorrowRequest]
    ) async -> [BorrowRequest] {
        let detailedRequests = await fetchBorrowRequestDetails(
            for: historyItems,
            preserving: existingRequests
        )

        do {
            let listedRequests = try await fetchAllBorrowRequests()
            return mergeBorrowRequests(detailedRequests, with: listedRequests)
        } catch {
#if DEBUG
            print("Failed to fetch pair borrow request list, keeping available snapshot: \(error)")
#endif
            return detailedRequests.isEmpty
                ? existingRequests
                : mergeBorrowRequests(detailedRequests, with: existingRequests)
        }
    }

    private func fetchBorrowRequestDetails(
        for historyItems: [PairHistoryItem],
        preserving existingRequests: [BorrowRequest] = []
    ) async -> [BorrowRequest] {
        let borrowRequestIds = historyItems
            .filter { $0.normalizedType == "borrow_request" }
            .map(\.id)
            .filter { $0 > 0 }
            .uniquedPreservingOrder()

        guard !borrowRequestIds.isEmpty else { return [] }

        let existingById = Dictionary(
            existingRequests.map { ($0.id, $0) },
            uniquingKeysWith: { current, _ in current }
        )
        var requests: [BorrowRequest] = []
        for id in borrowRequestIds {
            do {
                let response: BorrowRequestPayloadResponse = try await apiClient.request(
                    .borrowRequest(pairId: pairId, borrowRequestId: id)
                )
                requests.append(response.data)
            } catch {
#if DEBUG
                print("Failed to fetch borrow request detail \(id): \(error)")
#endif
                if let existingRequest = existingById[id] {
                    requests.append(existingRequest)
                }
            }
        }
        return requests
    }

    private func mergeBorrowRequests(
        _ primary: [BorrowRequest],
        with secondary: [BorrowRequest]
    ) -> [BorrowRequest] {
        var seenIds = Set<Int>()
        var merged: [BorrowRequest] = []

        for request in primary + secondary where seenIds.insert(request.id).inserted {
            merged.append(request)
        }

        return merged
    }

    private func fetchAllPairExpenses() async throws -> [Expense] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: ExpenseListResponse = try await apiClient.request(
                .listPairExpenses(pairId: pairId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    private func fetchAllPairDebts() async throws -> [Debt] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: DebtListResponse = try await apiClient.request(
                .listPairDebts(pairId: pairId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    private func fetchAllBorrowRequests() async throws -> [BorrowRequest] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: BorrowRequestListResponse = try await apiClient.request(
                .listBorrowRequests(pairId: pairId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    func createBorrowRequest(title: String, amount: String, note: String?, currencyCode: String) async -> Bool {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmount = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty,
              MoneyCodec.minorUnits(fromMajorString: normalizedAmount) ?? 0 > 0 else {
            errorMessage = "Enter a title and valid amount."
            return false
        }

        isLoading = true
        errorMessage = nil
        do {
            let request = CreateBorrowRequestRequest(
                title: normalizedTitle,
                amount: normalizedAmount,
                note: note?.trimmingCharacters(in: .whitespacesAndNewlines),
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
            )
            let response: BorrowRequestPayloadResponse = try await apiClient.request(
                .createBorrowRequest(pairId: pairId),
                method: "POST",
                body: request
            )
            borrowRequests.insert(response.data, at: 0)
            _ = try? await refreshPairHistorySnapshot()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func decideBorrowRequest(id: Int, decision: BorrowRequestDecisionValue) async -> Bool {
        await mutateBorrowRequest(
            endpoint: .borrowRequestDecision(pairId: pairId, borrowRequestId: id),
            body: BorrowRequestDecisionRequest(decision: decision)
        )
    }

    func startBorrowRequestCashDisbursement(id: Int) async -> Bool {
        await mutateBorrowRequest(
            endpoint: .borrowRequestDisbursements(pairId: pairId, borrowRequestId: id),
            body: BorrowRequestDisbursementRequest(method: .cash)
        )
    }

    func markBorrowRequestCashHandedOver(id: Int) async -> Bool {
        await mutateBorrowRequest(endpoint: .borrowRequestCashHandover(pairId: pairId, borrowRequestId: id))
    }

    func confirmBorrowRequestCashReceipt(id: Int) async -> Bool {
        await mutateBorrowRequest(endpoint: .borrowRequestCashReceipt(pairId: pairId, borrowRequestId: id))
    }

    func disputeBorrowRequestCashReceipt(id: Int) async -> Bool {
        await mutateBorrowRequest(endpoint: .borrowRequestCashDispute(pairId: pairId, borrowRequestId: id))
    }

    func cancelBorrowRequestDisbursement(id: Int) async -> Bool {
        await mutateBorrowRequest(endpoint: .cancelBorrowRequestDisbursement(pairId: pairId, borrowRequestId: id))
    }

    func previewConsolidation(
        targetCurrencyCode: String,
        obligationIds: [Int]? = nil,
        dueDate: String? = nil
    ) async -> ConsolidationProposal? {
        await requestConsolidation(
            endpoint: .pairConsolidationPreview(pairId: pairId),
            targetCurrencyCode: targetCurrencyCode,
            obligationIds: obligationIds,
            dueDate: dueDate
        )
    }

    func createConsolidation(
        targetCurrencyCode: String,
        obligationIds: [Int]? = nil,
        dueDate: String? = nil
    ) async -> ConsolidationProposal? {
        await requestConsolidation(
            endpoint: .pairConsolidations(pairId: pairId),
            targetCurrencyCode: targetCurrencyCode,
            obligationIds: obligationIds,
            dueDate: dueDate
        )
    }

    func decideConsolidation(id: Int, request: ConsolidationDecisionRequest) async -> Bool {
        isLoading = true
        errorMessage = nil

        do {
            let response: ConsolidationProposalPayloadResponse = try await apiClient.request(
                .pairConsolidationDecision(pairId: pairId, proposalId: id),
                method: "POST",
                body: request
            )
            latestConsolidationProposal = response.data
            await fetchPairDetails()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    private func mutateBorrowRequest(endpoint: APIEndpoints.Path, body: Encodable? = nil) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let response: BorrowRequestPayloadResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: body
            )
            upsertBorrowRequest(response.data)
            if (try? await refreshPairHistorySnapshot()) == nil {
                _ = await refreshPairSnapshot()
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    private func requestConsolidation(
        endpoint: APIEndpoints.Path,
        targetCurrencyCode: String,
        obligationIds: [Int]?,
        dueDate: String?
    ) async -> ConsolidationProposal? {
        isLoading = true
        errorMessage = nil
        do {
            let request = ConsolidationPreviewRequest(
                targetCurrencyCode: MoneyCodec.normalizedCurrencyCode(targetCurrencyCode) ?? "UZS",
                obligationIds: obligationIds?.isEmpty == false ? obligationIds : nil,
                dueDate: dueDate?.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            let response: ConsolidationProposalPayloadResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: request
            )
            latestConsolidationProposal = response.data
            isLoading = false
            return response.data
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return nil
        }
    }

    private func upsertBorrowRequest(_ borrowRequest: BorrowRequest) {
        if let index = borrowRequests.firstIndex(where: { $0.id == borrowRequest.id }) {
            borrowRequests[index] = borrowRequest
        } else {
            borrowRequests.insert(borrowRequest, at: 0)
        }
    }

}
