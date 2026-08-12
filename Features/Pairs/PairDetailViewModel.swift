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
    @Published private(set) var consolidationProposals: [ConsolidationProposal] = []
    /// What the consolidation LIST endpoint last answered — `true` after a 200,
    /// `false` after a `404 obligation_consolidation.disabled`, `nil` before the
    /// first answer.
    ///
    /// This is a **veto, not the capability**. `/enums` now publishes a top-level
    /// `features` node carrying `features.obligation_consolidation.enabled`
    /// (handoff §15.1), and `AppCapabilities` resolves the capability from it —
    /// which is what the entry points gate on. The handoff is explicit: "Stop
    /// inferring it from the 404."
    ///
    /// The 404 handling survives that migration for one reason: `capabilities` is
    /// only re-read at login and on `/me`, while the server's flag is
    /// admin-flippable and can go off inside a session. A live refusal is newer
    /// than the cached flag, so it still wins — but only downwards. It may never
    /// be the thing that turns the feature ON, because reading a capability out of
    /// an error code is what hid the entry point until the first refresh landed.
    ///
    /// `applyConsolidationCapability(_:)` clears a latched `false` when `/enums`
    /// later reports the feature back on, so an operator toggle can be picked up
    /// without relaunching.
    @Published private(set) var isConsolidationAvailable: Bool?
    @Published var isLoading: Bool = false
    @Published private(set) var isLoadingMoreHistory: Bool = false
    @Published var errorMessage: String?
    /// Wire field names the server's content filter refused on the last command.
    ///
    /// The cash-loan sheets carry a `title`, a `note` and a `reason`, and the
    /// refusal never arrives as a top-level `code` — only as
    /// `errors.<field>[0] == "moderation.objectionable_content"` (handoff §0.3
    /// S5). The flat banner therefore says "check the details" about three
    /// fields at once unless the sheet is handed the map.
    @Published var objectionableFields: Set<String> = []

    let pairId: Int
    private var realtimeObserver: RealtimeScopeObserver?
    private let refreshGate = RealtimeRefreshGate()
    /// Bumped by every writer of `historyItems`. `refreshPairHistorySnapshot`
    /// reads the list, awaits several requests, then writes it back, and it
    /// bypasses `refreshGate` — so a page appended by `loadMoreHistoryIfNeeded`
    /// during one of those awaits was silently discarded while the cursor
    /// advanced past it, making that page unreachable. Writers re-read the list
    /// after their last await and abandon the write if the revision moved.
    private var historyRevision: UInt = 0
    let realtimeRefreshDebounceNanoseconds: UInt64
    var onRealtimeRefreshOverride: ((ScopeUpdatedEvent) async -> Void)?
    private let apiClient: APIClient
    /// One idempotency key per cash-loan intent, outliving the sheet and the
    /// process so a retry replays instead of writing a second obligation.
    private let idempotencyStore: CashLoanIdempotencyStore
    /// The machine `code` from the most recent cash-loan refusal. Screens localize
    /// off `errorMessage`; this is for the few branches where *which* refusal it
    /// was changes what happens next rather than what is said.
    private var lastFailureCode: String?
    /// Whether a command issued from this screen is currently in flight.
    ///
    /// The commands used to guard on `isLoading`, which a BACKGROUND REFRESH also
    /// raises: `fetchPairDetails` sets it inside `refreshGate.run`'s `onStart` and
    /// the gate loops while events keep queueing, so on a slow link the flag stays
    /// up across several round trips. A Confirm receipt tapped inside that window
    /// was refused locally and reported as a failure — for the one command in the
    /// system that creates the obligation, with the signed document already
    /// dismissed. The double-tap guard has to mean "another COMMAND is running",
    /// which is what this flag says and `isLoading` never did.
    private var isCommandInFlight = false
    /// Whether the last cash-loan command was a replay rather than a fresh write.
    ///
    /// Creates answer 201 the first time and 200 on a replay, with
    /// `idempotent_replay` at the top level saying which. Both are successes, but
    /// only one of them recorded anything just now — telling a user their loan was
    /// "recorded" when the server merely replayed a write from a previous tap
    /// invites them to wonder whether they have made two.
    @Published private(set) var lastCommandWasReplay = false
    private let historyPageSize = 50

    init(
        pairId: Int,
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared,
        realtimeRefreshDebounceNanoseconds: UInt64 = 300_000_000
    ) {
        self.idempotencyStore = idempotencyStore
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
                await self.refreshConsolidationProposalsSnapshot()
                errorMessage = nil
                return
            } catch {
                // Do NOT clear what is already on screen. Wiping historyItems
                // here meant one failed refresh erased the entire pair money
                // conversation — the reader lost every loaded page because a
                // single request timed out. Keep the pages and treat the failure
                // as a stale-data condition instead.
                //
                // The legacy fallback below is only for the case where the
                // history endpoint has NEVER succeeded; once it has, falling
                // back would replace a richer, correct conversation with a
                // thinner one.
                let hasLoadedHistory = !historyItems.isEmpty
#if DEBUG
                print("Pair history endpoint failed: \(error)")
#endif
                if hasLoadedHistory {
                    errorMessage = ErrorMessageResolver.visibleMessage(for: error)
                    await refreshConsolidationProposalsSnapshot()
                    return
                }
            }

            await fetchLegacyPairDetails()
            await refreshConsolidationProposalsSnapshot()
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
        // A word in the thread moves no money, and the thread reloads itself —
        // `PairMessagesModel` carries its own observer for exactly this event.
        // Without this guard a message push would drag the history snapshot,
        // the pair and the due summary behind it, which is three requests for a
        // ledger that did not change.
        guard segments != [.messages] else { return }

        do {
            try await refreshPairHistorySnapshot()
            await refreshConsolidationProposalsSnapshot()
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
#if DEBUG
            print("Failed to refresh pair snapshot: \(error)")
#endif
            return false
        }
    }

    private func refreshExpensesSnapshot() async -> Bool {
        do {
            expenses = try await fetchAllPairExpenses()
            return true
        } catch {
#if DEBUG
            print("Failed to refresh pair expenses: \(error)")
#endif
            return false
        }
    }

    private func refreshDebtsSnapshot() async -> Bool {
        do {
            debts = try await fetchAllPairDebts()
            return true
        } catch {
#if DEBUG
            print("Failed to refresh pair debts: \(error)")
#endif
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
#if DEBUG
            print("Failed to refresh pair borrow requests: \(error)")
#endif
            return false
        }
    }

    private func refreshDueSummarySnapshot() async -> Bool {
        do {
            let dueEnvelope: APIResponse<PairDueSummary> = try await apiClient.request(.pairDue(pairId: pairId))
            dueSummary = dueEnvelope.data
            return true
        } catch {
#if DEBUG
            print("Failed to refresh pair due summary: \(error)")
#endif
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
        historyRevision &+= 1
        let requestRevision = historyRevision
        let response: PairHistoryResponse = try await apiClient.request(
            .pairHistory(pairId: pairId, cursor: nil, limit: historyPageSize)
        )
        var merge = Self.refreshedHistoryItems(page: response.data, preserving: historyItems)
        var nextHistoryItems = merge.items
        let nextBorrowRequests = await borrowRequestsSnapshot(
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
        // Re-merge against whatever `historyItems` holds NOW, after the last
        // await. A load-more that landed while the requests above were in flight
        // has already appended its page, and the merge computed before those
        // awaits does not contain it.
        if historyRevision != requestRevision {
            merge = Self.refreshedHistoryItems(page: response.data, preserving: historyItems)
            nextHistoryItems = merge.items
        }
        historyRevision &+= 1
        historyItems = nextHistoryItems
        // Page one's cursor points at page two. When older pages were preserved
        // they are already loaded, so taking that cursor would make the next
        // scroll-up re-walk ground the reader has already covered; the deeper
        // cursor we already hold is still the right place to continue from.
        if !merge.preservedOlderPages {
            historyPagination = response.pagination
        }
        expenses = []
        debts = []
        borrowRequests = nextBorrowRequests
        return true
    }

    func loadMoreHistoryIfNeeded(currentItemID: String) async {
        guard currentItemID == historyItems.last?.stableId,
              !isLoadingMoreHistory,
              historyPagination?.hasMore == true,
              let rawCursor = historyPagination?.nextCursor else {
            return
        }

        let cursor = rawCursor.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cursor.isEmpty else { return }

        isLoadingMoreHistory = true
        defer { isLoadingMoreHistory = false }

        do {
            let response: PairHistoryResponse = try await apiClient.request(
                .pairHistory(pairId: pairId, cursor: cursor, limit: historyPageSize)
            )
            let incomingBorrowRequests = await borrowRequestsSnapshot(
                for: response.data,
                preserving: borrowRequests
            )

            // Signals a concurrent refreshPairHistorySnapshot to re-merge rather
            // than overwrite this page with a snapshot taken before it existed.
            historyRevision &+= 1
            historyItems = Self.mergingHistoryItems(historyItems, with: response.data)
            historyPagination = response.pagination
            borrowRequests = mergeBorrowRequests(borrowRequests, with: incomingBorrowRequests)
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    /// A refresh must not destroy the reader's place in the thread.
    ///
    /// `MoneyChatLifecycleModifier` calls `scheduleRefresh()` from `.onAppear`,
    /// which SwiftUI re-fires when the view reappears after a `navigationDestination`
    /// pop — and app foregrounding, every realtime event, every borrow/cash
    /// action and every sheet dismissal route here too. Replacing the array with
    /// page one therefore threw away the three pages the reader had scrolled
    /// through on the single most common interaction in the chat.
    ///
    /// Preserved rows are scoped to those strictly OLDER than the refreshed
    /// page's oldest row rather than "everything page one does not mention":
    /// inside its own window the server has just spoken, so a row it deleted
    /// disappears instead of living forever in the local array. Both halves
    /// arrive newest-first and cannot overlap, so the result stays in
    /// chronological order without a re-sort. A row whose `event_at` cannot be
    /// parsed has no place in that ordering and is not carried over.
    static func refreshedHistoryItems(
        page: [PairHistoryItem],
        preserving existing: [PairHistoryItem]
    ) -> (items: [PairHistoryItem], preservedOlderPages: Bool) {
        guard !page.isEmpty,
              let pageOldest = page.compactMap({ DateParser.parse($0.eventAt) }).min() else {
            return (page, false)
        }

        let pageIds = Set(page.map(\.logicalId))
        let olderRows = existing.filter { item in
            guard !pageIds.contains(item.logicalId),
                  let eventAt = DateParser.parse(item.eventAt) else { return false }
            return eventAt <= pageOldest
        }

        guard !olderRows.isEmpty else { return (page, false) }
        return (page + olderRows, true)
    }

    static func mergingHistoryItems(
        _ existing: [PairHistoryItem],
        with incoming: [PairHistoryItem]
    ) -> [PairHistoryItem] {
        var seen = Set(existing.map(\.logicalId))
        return existing + incoming.filter { seen.insert($0.logicalId).inserted }
    }

    private func borrowRequestsSnapshot(
        for historyItems: [PairHistoryItem],
        preserving existingRequests: [BorrowRequest]
    ) async -> [BorrowRequest] {
        let existingById = Dictionary(
            existingRequests.map { ($0.id, $0) },
            uniquingKeysWith: { current, _ in current }
        )
        var embeddedRequests = historyItems.compactMap(\.borrowRequest)

        // History rows are built with `includeDetails: false`
        // (`BuildBorrowRequestDataAction.php:83-85`), so they carry no
        // `available_actions`, no `action_document` and no `cash_handover` — the
        // three things a card needs before it can offer anything. A cached detail
        // for the same revision is reused rather than refetched.
        for index in embeddedRequests.indices {
            let request = embeddedRequests[index]
            guard request.availableActions.isEmpty,
                  let cached = existingById[request.id],
                  cached.updatedAt == request.updatedAt,
                  !cached.availableActions.isEmpty else {
                continue
            }
            embeddedRequests[index] = cached
        }

        // Only unresolved records can have actions, so a settled or declined loan
        // is never fetched again just to be told it has none.
        let requestIDsNeedingDetail = embeddedRequests
            .filter { request in
                guard request.availableActions.isEmpty else { return false }
                guard let state = request.loanState else { return true }
                return !state.isTerminal
            }
            .map(\.id)
            .uniquedPreservingOrder()
        guard !requestIDsNeedingDetail.isEmpty else {
            return embeddedRequests
        }

        let apiClient = apiClient
        let pairId = pairId
        let detailedById = await withTaskGroup(
            of: (Int, BorrowRequest?).self,
            returning: [Int: BorrowRequest].self
        ) { group in
            for id in requestIDsNeedingDetail {
                group.addTask {
                    do {
                        let response: BorrowRequestPayloadResponse = try await apiClient.request(
                            .borrowRequest(pairId: pairId, borrowRequestId: id)
                        )
                        return (id, response.data)
                    } catch {
#if DEBUG
                        print("Failed to hydrate cash loan \(id): \(error)")
#endif
                        return (id, nil)
                    }
                }
            }

            var result: [Int: BorrowRequest] = [:]
            for await (id, request) in group {
                result[id] = request
            }
            return result
        }

        return embeddedRequests.map { detailedById[$0.id] ?? $0 }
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

    // The three pair-scoped lists are unpaginated. `ListPairExpensesController`,
    // `ListPairDebtsController:30` and `ListPairBorrowRequestsController:30-39`
    // each answer a bare `data` array — no `pagination` node, and `page` /
    // `per_page` are not even read — so driving them through
    // `PaginationSupport.collectAllPages` bought a second, identical GET the
    // moment a list reached the page size: with no pagination to consult,
    // `resolveHasMore` reads "came back full" as "there is more", and the
    // duplicate rows were then discarded by `appendUnique`. One call each.

    private func fetchAllPairExpenses() async throws -> [Expense] {
        let response: ExpenseListResponse = try await apiClient.request(
            .listPairExpenses(pairId: pairId)
        )
        return response.data
    }

    private func fetchAllPairDebts() async throws -> [Debt] {
        let response: DebtListResponse = try await apiClient.request(
            .listPairDebts(pairId: pairId)
        )
        return response.data
    }

    private func fetchAllBorrowRequests() async throws -> [BorrowRequest] {
        let response: BorrowRequestListResponse = try await apiClient.request(
            .listBorrowRequests(pairId: pairId)
        )
        return response.data
    }

    /// The borrower asks. UZS only — `currency_code` is validated with
    /// `Rule::in(['UZS'])`, so the currency is not a choice and is not taken as a
    /// parameter.
    func createBorrowRequest(
        title: String,
        amount: String,
        note: String?,
        repayment: CashLoanRepaymentInput
    ) async -> Bool {
        objectionableFields = []
        // `title` is `max:255` (`CreatePairBorrowRequestController.php:41`) and
        // the composer clamps nothing, so the cap is applied here — before the
        // idempotency intent is built from it, or a retry would key on a
        // different string than the write it is retrying.
        let normalizedTitle = Self.trimmedFreeText(title, limit: CreateDebtFieldLimits.title) ?? ""
        let resolvedCurrencyCode = CreateBorrowRequestRequest.requiredCurrencyCode
        // `amount` arrives as *display* text: grouped with spaces, and on a ru/uz
        // .decimalPad the separator the user gets is a comma. The endpoint
        // validates it with `regex:/^\d+(?:\.\d{1,2})?$/`, which both of those
        // fail outright, so the value is re-serialized from minor units the way
        // every other create path does (DebtDomainSupport.buildPairRequest).
        // Sanitizing first drops a fraction the currency cannot settle, which is
        // the same rule the field enforces — a tiyin on a UZS request comes back
        // as 422 amount.sub_unit_not_allowed.
        let sanitizedAmount = MoneyInput.sanitize(amount, currencyCode: resolvedCurrencyCode)
        guard !normalizedTitle.isEmpty,
              let amountMinor = MoneyCodec.minorUnits(fromMajorString: sanitizedAmount),
              amountMinor > 0 else {
            errorMessage = "enter_title_and_valid_amount".localized
            return false
        }

        isLoading = true
        errorMessage = nil
        lastCommandWasReplay = false
        // Creating a borrow request is a cash-loan command like any other and
        // carries a key: two taps on a slow connection would otherwise open two
        // requests for the same money.
        let intent = "create-borrow-request:\(pairId):\(normalizedTitle):\(amountMinor):\(repayment.type.rawValue):\(repayment.dueDate ?? "")"
        do {
            let request = CreateBorrowRequestRequest(
                title: normalizedTitle,
                amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
                // The one cash-loan write that used to trim without capping.
                // `note` is `max:2000` (`CreatePairBorrowRequestController.php:43`)
                // and this composer has no clamp of its own, so an over-long
                // note reached the server as a 422 naming no field.
                note: Self.trimmedFreeText(note, limit: CreateDebtFieldLimits.note),
                repayment: repayment,
                currencyCode: resolvedCurrencyCode
            )
            let response: CashLoanCommandResponse = try await apiClient.request(
                .createBorrowRequest(pairId: pairId),
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            idempotencyStore.clear(for: intent)
            lastCommandWasReplay = response.idempotentReplay
            upsertBorrowRequest(response.data)
            _ = try? await refreshPairHistorySnapshot()
            isLoading = false
            return true
        } catch {
            isLoading = false
            if Self.isTerminalCashLoanRefusal(error) {
                idempotencyStore.clear(for: intent)
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return false
        }
    }

    // MARK: - Cash-loan commands
    //
    // Every one of these carries an `Idempotency-Key` header, which the server
    // reads from the header alone and rejects unless it is a UUID
    // (`CashLoanIdempotency.php:26-37`). The key is keyed on the *intent*, not
    // the attempt: a retry after a timeout must reuse it, or two taps of Confirm
    // receipt write two obligations against one handover of cash.
    //
    // The endpoint always comes from the server's own `available_actions[].href`
    // when one is available, and falls back to a locally built route only if the
    // href is unusable. The server, not this file, decides who may act.

    /// The lender accepts the borrower's terms and declares the cash handed over,
    /// in one atomic command. Requires the hash of the document just displayed.
    func handOverCash(
        borrowRequestId: Int,
        acceptedDocumentHash: String,
        action: CashLoanAvailableAction? = nil,
        documentLocale: String? = nil
    ) async -> Bool {
        await performCashLoanCommand(
            intent: "handover:\(borrowRequestId):\(acceptedDocumentHash)",
            endpoint: action?.endpoint ?? .loanHandover(borrowRequestId: borrowRequestId),
            body: CashLoanAcceptanceRequest(acceptedDocumentHash: acceptedDocumentHash),
            documentLocale: documentLocale
        )
    }

    /// The borrower confirms receipt. This is the only event in the whole system
    /// that creates the obligation.
    func confirmCashReceipt(
        cashHandoverId: Int,
        acceptedDocumentHash: String,
        action: CashLoanAvailableAction? = nil,
        documentLocale: String? = nil
    ) async -> Bool {
        await performCashLoanCommand(
            intent: "confirm-receipt:\(cashHandoverId):\(acceptedDocumentHash)",
            endpoint: action?.endpoint ?? .cashHandoverConfirmReceipt(cashHandoverId: cashHandoverId),
            body: CashLoanAcceptanceRequest(acceptedDocumentHash: acceptedDocumentHash),
            documentLocale: documentLocale
        )
    }

    /// The borrower disputes. Not terminal — confirm stays available afterwards.
    func disputeCashHandover(
        cashHandoverId: Int,
        reason: CashHandoverDisputeReason,
        detail: String?,
        action: CashLoanAvailableAction? = nil
    ) async -> Bool {
        let trimmedDetail = Self.trimmedFreeText(detail)
        guard !reason.requiresDetail || trimmedDetail != nil else {
            errorMessage = "loan_reason_detail_required".localized
            return false
        }
        return await performCashLoanCommand(
            intent: "dispute:\(cashHandoverId):\(reason.rawValue):\(trimmedDetail ?? "")",
            endpoint: action?.endpoint ?? .cashHandoverDispute(cashHandoverId: cashHandoverId),
            body: CashLoanReasonRequest(reasonCode: reason.rawValue, reason: trimmedDetail)
        )
    }

    /// The lender takes the handover back. Available in every unresolved state,
    /// including disputed and expired.
    func withdrawCashHandover(
        cashHandoverId: Int,
        reason: CashHandoverWithdrawReason,
        detail: String?,
        action: CashLoanAvailableAction? = nil
    ) async -> Bool {
        let trimmedDetail = Self.trimmedFreeText(detail)
        guard !reason.requiresDetail || trimmedDetail != nil else {
            errorMessage = "loan_reason_detail_required".localized
            return false
        }
        return await performCashLoanCommand(
            intent: "withdraw:\(cashHandoverId):\(reason.rawValue):\(trimmedDetail ?? "")",
            endpoint: action?.endpoint ?? .cashHandoverWithdraw(cashHandoverId: cashHandoverId),
            body: CashLoanReasonRequest(reasonCode: reason.rawValue, reason: trimmedDetail)
        )
    }

    /// Lender only, and only while the request is PENDING. Takes a free-text
    /// reason and no `reason_code`.
    func declineLoanRequest(
        borrowRequestId: Int,
        reason: String? = nil,
        action: CashLoanAvailableAction? = nil
    ) async -> Bool {
        let trimmedReason = Self.trimmedFreeText(reason)
        return await performCashLoanCommand(
            intent: "decline:\(borrowRequestId)",
            endpoint: action?.endpoint ?? .loanDecline(borrowRequestId: borrowRequestId),
            body: CashLoanPlainReasonRequest(reason: trimmedReason)
        )
    }

    /// The borrower who created the request withdraws it, while it is PENDING.
    func cancelLoanRequest(
        borrowRequestId: Int,
        reason: String? = nil,
        action: CashLoanAvailableAction? = nil
    ) async -> Bool {
        let trimmedReason = Self.trimmedFreeText(reason)
        return await performCashLoanCommand(
            intent: "cancel:\(borrowRequestId)",
            endpoint: action?.endpoint ?? .loanCancel(borrowRequestId: borrowRequestId),
            body: CashLoanPlainReasonRequest(reason: trimmedReason)
        )
    }

    /// Step 1 of the lender-records-cash-already-given path. Creates nothing
    /// durable but a 15-minute review token, and is the one cash-loan write that
    /// takes no `Idempotency-Key`.
    func reviewCashLoanRecord(
        principalAmount: String,
        cashHandedOverOn: String,
        repayment: CashLoanRepaymentInput,
        title: String?,
        note: String?
    ) async -> CashLoanReviewResponse? {
        objectionableFields = []
        let resolvedCurrency = CreateBorrowRequestRequest.requiredCurrencyCode
        let sanitizedAmount = MoneyInput.sanitize(principalAmount, currencyCode: resolvedCurrency)
        guard let amountMinor = MoneyCodec.minorUnits(fromMajorString: sanitizedAmount),
              amountMinor > 0 else {
            errorMessage = "enter_title_and_valid_amount".localized
            return nil
        }

        isLoading = true
        errorMessage = nil
        do {
            let request = CashLoanReviewRequest(
                principalAmount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
                currencyCode: resolvedCurrency,
                cashHandedOverOn: cashHandedOverOn,
                repayment: repayment,
                // `title` is `max:255` here, not the 1000 the reasons get; it
                // used to ride the default and was saved only by the field's own
                // clamp (`CreatePairCashLoanReviewController.php:60`).
                title: Self.trimmedFreeText(title, limit: CreateDebtFieldLimits.title),
                note: Self.trimmedFreeText(note, limit: CreateDebtFieldLimits.note)
            )
            let response: CashLoanReviewResponse = try await apiClient.request(
                .cashLoanReview(pairId: pairId),
                method: "POST",
                body: request
            )
            isLoading = false
            return response
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return nil
        }
    }

    /// Step 2.
    ///
    /// Returns whether the review token is still worth holding on a failure, not
    /// just whether the call succeeded. The distinction decides between two bad
    /// outcomes: minting a fresh token after a write that actually landed records
    /// the same cash twice, while holding a token the server has finished with
    /// re-presents the same document and earns the same refusal forever, with no
    /// way out but closing the sheet.
    ///
    /// Only the server can tell them apart, and it does — through the code on the
    /// refusal.
    func commitCashLoanRecord(
        reviewToken: String,
        acceptedDocumentHash: String,
        documentLocale: String? = nil
    ) async -> CashLoanCommitOutcome {
        let succeeded = await performCashLoanCommand(
            intent: "cash-loan-record:\(reviewToken)",
            endpoint: .cashLoanRecord(pairId: pairId),
            body: CashLoanRecordCommitRequest(
                reviewToken: reviewToken,
                acceptedDocumentHash: acceptedDocumentHash
            ),
            documentLocale: documentLocale
        )
        if succeeded { return .committed }
        return Self.commitOutcome(forFailureCode: lastFailureCode)
    }

    /// The failure half of `commitCashLoanRecord`, separated so the rule can be
    /// asserted without a live pair and a network. `nonisolated` because it reads
    /// nothing but its argument.
    nonisolated static func commitOutcome(forFailureCode code: String?) -> CashLoanCommitOutcome {
        isReviewTokenSpent(code) ? .reviewSpent : .retryable
    }

    /// The review is over as far as the server is concerned, whatever the local
    /// clock says. `review_not_found`, `review_expired` and `review_already_used`
    /// are the token's own lifecycle; `agreement_terms_changed` and
    /// `reviewed_document_missing` mean the document behind it no longer matches,
    /// which re-reviewing is the only fix for.
    nonisolated private static func isReviewTokenSpent(_ code: String?) -> Bool {
        guard let code else { return false }
        return [
            "cash_loan.review_not_found",
            "cash_loan.review_expired",
            "cash_loan.review_already_used",
            "cash_loan.reviewed_document_missing",
            "cash_loan.agreement_terms_changed"
        ].contains(code)
    }

    /// The immutable signed statements, readable by either party. Behind the
    /// narrower `identity.session` gate, so this must NOT be hidden behind the
    /// app's own identity-verified check: a suspended or re-verifying user is
    /// exactly who needs to read what they signed.
    /// Returns the whole payload, not just the signatures. In four of the six
    /// evidence-bearing states only the lender has signed, and the `case` block is
    /// the only account of what became of their declaration — which is precisely
    /// what a reader in a disagreement opened this screen for.
    func loadCashLoanAgreements(borrowRequestId: Int) async -> CashLoanAgreementsResponse.Payload? {
        errorMessage = nil
        do {
            let response: CashLoanAgreementsResponse = try await apiClient.request(
                .loanAgreements(borrowRequestId: borrowRequestId)
            )
            return response.data
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return nil
        }
    }

    /// Trims and caps a free-text field, or nil when there is nothing left.
    ///
    /// The limit is per-field because the server's is: `reason` on dispute,
    /// withdraw, decline and cancel is `max:1000`
    /// (`DisputeCashHandoverController.php:38`), a `title` is `max:255` and a
    /// `note` is `max:2000` (`CreatePairCashLoanReviewController.php:60-61`).
    /// Truncating a note at 1000 would silently drop half of what the lender
    /// wrote into a document they are about to sign — which is exactly what the
    /// old default did to the `title` call below, harmlessly only because the
    /// field itself already stopped at 255.
    ///
    /// The cut goes through `ComposerTextClamp`, so what is sent is measured the
    /// way Laravel's `max:` measures it (`mb_strlen`, i.e. code points) rather
    /// than in Swift `Character`s, which disagree on emoji.
    private static func trimmedFreeText(
        _ value: String?,
        limit: Int = CreateDebtFieldLimits.reason
    ) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return ComposerTextClamp.clamped(trimmed, to: limit)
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
            dueDate: dueDate,
            storesResult: false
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
            dueDate: dueDate,
            storesResult: true
        )
    }

    func decideConsolidation(id: Int, request: ConsolidationDecisionRequest) async -> Bool {
        guard !isCommandInFlight else { return false }
        isCommandInFlight = true
        isLoading = true
        errorMessage = nil

        do {
            let response: ConsolidationProposalPayloadResponse = try await apiClient.request(
                .pairConsolidationDecision(pairId: pairId, proposalId: id),
                method: "POST",
                body: request
            )
            upsertConsolidationProposal(response.data)
            await fetchPairDetails()
            isLoading = false
            isCommandInFlight = false
            return true
        } catch {
            isLoading = false
            isCommandInFlight = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return false
        }
    }

    func consolidationProposal(id: Int) async -> ConsolidationProposal? {
        do {
            let response: ConsolidationProposalPayloadResponse = try await apiClient.request(
                .pairConsolidation(pairId: pairId, proposalId: id)
            )
            upsertConsolidationProposal(response.data)
            return response.data
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return nil
        }
    }

    /// Issues one cash-loan command.
    ///
    /// Three things here are contract, not style:
    ///
    /// 1. **The idempotency key is minted per intent and survives the failure.**
    ///    It is cleared only once the command has definitively resolved — a 2xx,
    ///    or a refusal that retrying cannot change. A network timeout keeps it, so
    ///    the retry replays rather than double-writes.
    /// 2. **`X-Locale` is pinned to the locale the document was rendered under**,
    ///    when the caller knows it. The `content_hash` being posted covers exactly
    ///    one language, and if the user switched the app language between reading
    ///    the document and tapping accept, the standing header would no longer
    ///    match the hash — a 409 on the one screen where a retry loop is worst.
    /// 3. **A 200 is a success.** Creates answer 201 first and 200 on replay, so
    ///    `idempotent_replay` is information, not an error.
    @discardableResult
    private func performCashLoanCommand(
        intent: String,
        endpoint: APIEndpoints.Path,
        body: Encodable,
        documentLocale: String? = nil
    ) async -> Bool {
        guard !isCommandInFlight else { return false }
        isCommandInFlight = true
        isLoading = true
        errorMessage = nil
        objectionableFields = []

        lastFailureCode = nil
        lastCommandWasReplay = false
        var headers = [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
        if let documentLocale, !documentLocale.isEmpty {
            headers[APIClientHeaders.locale] = documentLocale
        }

        do {
            let response: CashLoanCommandResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: body,
                headers: headers
            )
            idempotencyStore.clear(for: intent)
            lastCommandWasReplay = response.idempotentReplay
            upsertBorrowRequest(response.data)
            if (try? await refreshPairHistorySnapshot()) == nil {
                _ = await refreshPairSnapshot()
            }
            isLoading = false
            isCommandInFlight = false
            return true
        } catch {
            isLoading = false
            isCommandInFlight = false
            if Self.isTerminalCashLoanRefusal(error) {
                idempotencyStore.clear(for: intent)
            }
            lastFailureCode = Self.serverCode(of: error)
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            // Dispute and withdraw both send a screened `reason`
            // (`DisputeCashHandoverController.php:40`), so this funnel carries
            // the field map too.
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return false
        }
    }

    private static func serverCode(of error: Error) -> String? {
        guard case APIError.serverError(let payload) = error else { return nil }
        return payload.code
    }

    /// Whether a refusal means "this command is over", so its key may be dropped.
    ///
    /// Retrying will not change a 403, a 404 or a validation error. It also will
    /// not change a state conflict — except `idempotency_key_reused`, which says
    /// the key is bound to a *different* payload and so is the one 409 where the
    /// key must be released for the next distinct attempt.
    ///
    /// Everything else — transport failures, 429s, 5xx — keeps the key, because
    /// the write may have landed and the retry must be allowed to replay it.
    private static func isTerminalCashLoanRefusal(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        if payload.code == "cash_loan.idempotency_key_reused" { return true }
        switch payload.status {
        case 403, 404, 409, 422:
            return true
        default:
            return false
        }
    }

    private func requestConsolidation(
        endpoint: APIEndpoints.Path,
        targetCurrencyCode: String,
        obligationIds: [Int]?,
        dueDate: String?,
        storesResult: Bool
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
            if storesResult {
                upsertConsolidationProposal(response.data)
            }
            isLoading = false
            return response.data
        } catch {
            isLoading = false
            // Preview and create run the same gate the list does, so a refusal
            // here retires the entry point too rather than leaving a control that
            // can only fail.
            if Self.isConsolidationDisabledRefusal(error) {
                isConsolidationAvailable = false
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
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

    func reviewableConsolidationProposal(for userId: Int?) -> ConsolidationProposal? {
        guard let userId else { return nil }
        return consolidationProposals.first {
            $0.id > 0 && $0.status == 1 && $0.reviewerId == userId
        }
    }

    /// Clear a latched 404 veto once `/enums` reports the feature back on.
    ///
    /// Without this the guard in `refreshConsolidationProposalsSnapshot()` is a
    /// one-way door: one `404 obligation_consolidation.disabled` stops the route
    /// from ever being probed again, so an operator turning the feature on
    /// mid-session — which `/enums` reflects within its cache window — could never
    /// bring the entry point back for this screen. The capability flag is the
    /// thing allowed to re-open it; the veto only ever closes.
    func applyConsolidationCapability(_ enabled: Bool) {
        guard enabled, isConsolidationAvailable == false else { return }
        isConsolidationAvailable = nil
    }

    private func refreshConsolidationProposalsSnapshot() async {
        // A live refusal outranks the cached capability until `/enums` says
        // otherwise — `applyConsolidationCapability(_:)` is what lifts this.
        guard isConsolidationAvailable != false else { return }

        do {
            let response: ConsolidationProposalListResponse = try await apiClient.request(
                .pairConsolidations(pairId: pairId)
            )
            consolidationProposals = response.data
            latestConsolidationProposal = response.data.first
            isConsolidationAvailable = true
        } catch {
            if Self.isConsolidationDisabledRefusal(error) {
                isConsolidationAvailable = false
                return
            }
#if DEBUG
            print("Failed to refresh pair consolidation proposals: \(error)")
#endif
        }
    }

    /// The feature gate's own refusal, told apart from every other 404 by its
    /// code. `EnsureObligationConsolidationEnabledAction.php:21-25` is the only
    /// thing on this route that answers `obligation_consolidation.disabled`;
    /// matching on the status alone would let a deleted pair, or a proxy that
    /// never reached Laravel, take the feature down for the rest of the session.
    private static func isConsolidationDisabledRefusal(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        return payload.code == "obligation_consolidation.disabled"
    }

    private func upsertConsolidationProposal(_ proposal: ConsolidationProposal) {
        guard proposal.id > 0 else { return }
        if let index = consolidationProposals.firstIndex(where: { $0.id == proposal.id }) {
            consolidationProposals[index] = proposal
        } else {
            consolidationProposals.insert(proposal, at: 0)
        }
        latestConsolidationProposal = consolidationProposals.first
    }

}
