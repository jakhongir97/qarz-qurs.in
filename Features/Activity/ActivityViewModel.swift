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
    /// Whether a load has already resolved this ledger — including resolving it to
    /// *empty*, which is the ordinary state for a new account.
    ///
    /// The tab's `.task` re-fires on every re-entry, so gating the auto-fetch on
    /// `obligations.isEmpty` meant an empty account re-fetched every single time
    /// the user tapped Activity, replaying the loading skeleton and flashing the
    /// summary chips from "—" to "0" on each visit. "Never loaded" and "loaded,
    /// and there is nothing" are different facts and need different flags.
    ///
    /// A load that *failed* deliberately leaves this false, so re-entering the tab
    /// still retries rather than freezing the reader on a stale error.
    @Published private(set) var hasCompletedInitialLoad = false
    /// §7: non-nil when balances rows were restored from the offline snapshot.
    @Published private(set) var snapshotCapturedAt: Date?
    /// Whether the server cut the ledger off rather than running out of rows.
    ///
    /// `ListCurrentUserBalanceItemsAction` applies `limit($limit)` with
    /// `$limit = max(1, min($filters['limit'] ?? 100, 200))` and then reports
    /// `items_count` as the count AFTER the cut, so a full page looks exactly like
    /// a complete one: `loadedCount < totalCount` is `200 < 200`, `hasMore` goes
    /// false on the first page, and the summary chips print a confident total that
    /// is really a floor. A page that comes back at the ceiling is evidence of
    /// truncation, not of completeness, so it is recorded here and the chips keep
    /// their "+" form.
    ///
    /// Evidence, though — not a verdict. Since §12.5 the client pages PAST the
    /// ceiling with `before_id`, so a full page followed by a page of FRESH rows
    /// proves the server honours the cursor and nothing was cut; only a walk that
    /// ends at the cap is truly truncated. The flag is therefore resolved per
    /// direction as pages land (`truncatedByType`) rather than latched until the
    /// next full reset — the latch stamped "cut at 200 rows per direction" onto a
    /// CSV export that had just drained every row.
    @Published private(set) var isTruncated = false

    private let apiClient: APIClient
    private let balancesRepository: MeBalancesRepository
    /// Injected the same way `PairsViewModel` takes it, rather than reached for as a
    /// singleton: the counterparty-name resolution below is trust-critical copy and
    /// the shared instance can only ever talk to the real network, which left it
    /// unreachable from a test.
    private let pairSnapshotRepository: PairSnapshotRepository
    /// The app-wide owner of the adopted set (`AppState`), so the tab badge and
    /// this card can never disagree. Weak: the store outlives every view model,
    /// never the other way round. Nil only in tests and previews, where the card
    /// is the whole world.
    private weak var inboxStore: CashPaymentRequestInboxStore?
    private let pageSize = 20
    /// The most rows one `/me/balances` call can return per direction.
    ///
    /// Deliberately not `pageSize`, and deliberately not a literal: the endpoint
    /// ignores `page`/`per_page` and reads only `limit`, which the client sends as
    /// `meBalancesMaxLimit`, and the server clamps to that same 200. Reading the
    /// ceiling off the request that produced the page is what keeps this from
    /// desyncing the day either side moves it.
    static var serverRowCapPerDirection: Int { APIEndpoints.meBalancesMaxLimit }
    // The export drains the ledger before writing, so it needs its own ceiling:
    // 100 sweeps is ~4,000 rows across both directions, past any personal ledger.
    private let exportMaxPageSweeps = 100
    private var payItems: [MeBalanceItem] = []
    private var receiveItems: [MeBalanceItem] = []
    private var isReconciling = false
    /// A refresh that arrived while a load or a page append was in flight. Parked
    /// rather than dropped: `resetPagination()` cannot run mid-append, but throwing
    /// the refresh away left the ledger stale underneath a pending-cash card that
    /// had just reloaded — half the screen refreshed, and nothing said so.
    private var queuedForcedRefresh = false
    /// Only the newest server sweep may replace the inbox. A local adoption or
    /// completed action increments this too, invalidating any older response.
    private var cashPaymentInboxRevision: UInt = 0
    private var nextPageByType: [BalanceType: Int] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, 1) }
    )
    private var hasMoreByType: [BalanceType: Bool] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, true) }
    )
    /// Whether THIS direction's walk currently ends at the server's ceiling. Pay
    /// and receive are two independent sequences and either one can be the cut
    /// half, so the published `isTruncated` is the OR of the two.
    private var truncatedByType: [BalanceType: Bool] = [:]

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
        balancesRepository: MeBalancesRepository = .shared,
        pairSnapshotRepository: PairSnapshotRepository = .shared
    ) {
        self.apiClient = apiClient
        self.balancesRepository = balancesRepository
        self.pairSnapshotRepository = pairSnapshotRepository
    }

    func fetchObligations(forceRefresh: Bool = false) async {
        // resetPagination() must never run while a page append is outstanding, or the
        // resumed loadMore appends stale pages onto the reset list and silently drops a
        // page of rows — so a refresh arriving mid-flight waits for that append instead.
        if isLoading || isLoadingMore {
            queuedForcedRefresh = queuedForcedRefresh || forceRefresh
            return
        }

        var nextForceRefresh = forceRefresh
        repeat {
            queuedForcedRefresh = false
            await performFetchObligations(forceRefresh: nextForceRefresh)
            nextForceRefresh = queuedForcedRefresh
        } while queuedForcedRefresh
    }

    private func performFetchObligations(forceRefresh: Bool) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        resetPagination()
        snapshotCapturedAt = nil
        let collectedErrors = await fetchNextPages(forceRefresh: forceRefresh)
        errorMessage = resolveLoadErrorMessage(from: collectedErrors)

        // Only a load that ran to completion AND succeeded counts as resolved. A
        // cancelled one (the user left the tab mid-flight) holds incomplete pages,
        // a failed one must stay retryable on the next visit — and a
        // snapshot-backed one (§7) fills the screen without satisfying the
        // fetch, or the offline banner latches on an online device.
        if errorMessage == nil, !Task.isCancelled, snapshotCapturedAt == nil {
            hasCompletedInitialLoad = true
        }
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
                // The cursor has to come off the list being REBUILT, not off the
                // accumulated one the screen still holds: that one's oldest id is
                // the oldest row of the LAST page, so every page from 2 to N asked
                // for the same rows and `appendUnique` threw them away — the
                // reconcile handed back a ledger missing everything in between.
                let result = await fetchBalancesPageResult(
                    type: type,
                    page: page,
                    perPage: pageSize,
                    forceRefresh: true,
                    beforeId: page > 1 ? items.compactMap(\.obligationId).min() : nil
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
        let previousCount = obligations.count
        let collectedErrors = await fetchNextPages(forceRefresh: false)
        if obligations.count == previousCount,
           let firstError = BalanceType.allCases.compactMap({ collectedErrors[$0] }).first {
            errorMessage = firstError
        } else if !collectedErrors.isEmpty {
            errorMessage = Self.partialLoadFailureMessage(failedTypes: Set(collectedErrors.keys))
        }
        // Lowered before the parked refresh runs, not in a `defer`: `fetchObligations`
        // reads this flag and would queue itself all over again behind the deferred reset.
        isLoadingMore = false

        if queuedForcedRefresh {
            queuedForcedRefresh = false
            await fetchObligations(forceRefresh: true)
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
                forceRefresh: forceRefresh && page == 1,
                beforeId: beforeIdCursor(for: type, page: page)
            )

            switch result {
            case .success(let data):
                applyPage(data, for: type, requestedPage: page)
            case .failure(let error):
                if let message = Self.messageUnlessIdentityGate(for: error) {
                    collectedErrors[type] = message
                }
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

        // §0.0.20 ships `has_more`, and where it is present it settles both
        // questions this block used to infer. Nothing else can: a page landing
        // exactly ON the ceiling is indistinguishable from a cut one by row count,
        // so the heuristic below has to assume "cut" — which on a ledger of
        // exactly 200 rows means a permanent truncation footnote over a complete
        // list. The server knows the difference and now says it.
        var hasMore: Bool
        if let serverHasMore = data.hasMore {
            hasMore = serverHasMore
            // The footnote follows the same source: more rows exist than this
            // direction has loaded, so the ledger on screen really is cut.
            truncatedByType[type] = serverHasMore
        } else {
            hasMore = PaginationSupport.resolveHasMoreForBalances(
                pagination: data.pagination,
                // `total_count` is the whole filtered query (§0.0.20); `items_count`
                // is the deprecated per-page alias and stays as the fallback for a
                // server that predates it.
                totalCount: data.resolvedTotalCount,
                fetchedCount: incomingItems.count,
                loadedCount: loadedCount,
                pageSize: pageSize
            )
            // A page at the server's ceiling was cut, not exhausted — and the
            // count math alone would end the walk right there (`items_count` is
            // the per-page count, so `loadedCount < totalCount` reads 200 < 200 at
            // the cap). Since §12.5 the client PAGES past the cut with
            // `before_id`, so the cap must FORCE hasMore true. The truncation
            // footnote survives only for the pre-cursor server, whose repeated
            // identical page ends the walk via `appendedCount == 0` below — that
            // guard runs LAST so the forced true can never loop it — at which
            // point the ledger really was cut and the "+" chips keep saying so.
            if incomingItems.count >= Self.serverRowCapPerDirection {
                truncatedByType[type] = true
                hasMore = true
            }
        }
        if requestedPage > 1, appendedCount == 0 {
            hasMore = false
        }
        // A follow-up page that brought rows we did not have — or that came back
        // under the ceiling at all, an empty page included — is the cursor
        // working: this direction was paged PAST the cut, not stopped at it. The
        // pre-cursor server can reach neither test; it answers `before_id` with
        // the same full page, which appends nothing and is not under the cap, so
        // its note survives. That server is the only one the note was ever for.
        //
        // Skipped entirely when `has_more` answered above: there the footnote is a
        // statement of fact from the server, and inferring it away from the shape
        // of one page would drop a warning the server is still making.
        if data.hasMore == nil,
           requestedPage > 1,
           appendedCount > 0 || incomingItems.count < Self.serverRowCapPerDirection {
            truncatedByType[type] = false
        }
        isTruncated = truncatedByType.values.contains(true)

        hasMoreByType[type] = hasMore
        nextPageByType[type] = requestedPage + 1
    }

    private func resetPagination() {
        payItems = []
        receiveItems = []
        // Cleared with the pages it describes: a refresh that comes back under the
        // ceiling must not leave the truncation footnote and the "+" chips
        // standing over a ledger that is now complete.
        truncatedByType = [:]
        isTruncated = false
        // `itemByObligationID` is rebuilt wholesale at the end of the fetch;
        // clearing it up front only strips Pay Now buttons and counterparty
        // lines off rows that are still on screen mid-refresh.
        for type in BalanceType.allCases {
            nextPageByType[type] = 1
            hasMoreByType[type] = true
        }
    }

    /// §12.5: the keyset cursor for a follow-up page — the oldest obligation
    /// already loaded in this direction. Nil on page one.
    private func beforeIdCursor(for type: BalanceType, page: Int) -> Int? {
        guard page > 1 else { return nil }
        let items = type == .pay ? payItems : receiveItems
        return items.compactMap(\.obligationId).min()
    }

    /// - Parameter beforeId: the keyset cursor for THIS page, supplied by the
    ///   caller. It cannot be derived here: the reconcile walks a list it is
    ///   rebuilding from scratch, and reading the accumulated `payItems` /
    ///   `receiveItems` instead handed every page past the first the same
    ///   globally-oldest id — so pages 2…N-1 all re-fetched the last page and
    ///   `appendUnique` dropped them, silently deleting the middle of the ledger.
    private func fetchBalancesPageResult(
        type: BalanceType,
        page: Int,
        perPage: Int,
        forceRefresh: Bool,
        beforeId: Int?
    ) async -> Result<MeBalancesData, Error> {
        do {
            // §12.5 / backend §14: `before_id` pages past the 200-row ceiling on
            // a server that supports it; the old server ignores the parameter
            // and returns the same first page, whose rows appendUnique drops —
            // one wasted call, then `appendedCount == 0` ends the paging.
            let response: APIResponse<MeBalancesData> = try await apiClient.request(
                .meBalances(
                    type: type,
                    limit: APIEndpoints.meBalancesMaxLimit,
                    beforeId: beforeId
                )
            )
            return .success(response.data)
        } catch {
            if !forceRefresh, page == 1 {
                let outcome = await balancesRepository.fetchOutcome(
                    type: type,
                    forceRefresh: false
                )
                if case .success(let restored) = outcome {
                    // §7: a snapshot-backed page fills the screen but must not
                    // satisfy `hasCompletedInitialLoad` — the restore latch bug.
                    if let capturedAt = restored.snapshotCapturedAt {
                        snapshotCapturedAt = capturedAt
                    }
                    return .success(restored.data)
                }
            }
            return .failure(error)
        }
    }

    func item(for obligationID: Int) -> MeBalanceItem? {
        itemByObligationID[obligationID]
    }

    /// Restores the complete pending-cash inbox from the server. This is separate
    /// from the balance load because the two cards have independent failure
    /// states and the cash route is paginated while `/me/balances` is not.
    func refreshPendingCashPaymentRequests(currentUserId: Int? = nil) async {
        cashPaymentInboxRevision &+= 1
        let refreshRevision = cashPaymentInboxRevision
        cashPaymentErrorMessage = nil
        do {
            var page = 1
            var recovered: [CashPaymentRequest] = []

            while true {
                let payload: FlexibleListPayload<CashPaymentRequest> = try await apiClient.request(
                    .meCashPaymentRequests(page: page, perPage: 100)
                )
                for request in payload.items {
                    if let index = recovered.firstIndex(where: { $0.id == request.id }) {
                        recovered[index] = request
                    } else {
                        recovered.append(request)
                    }
                }

                guard let pagination = payload.pagination, pagination.hasMorePages else { break }
                let nextPage = pagination.currentPage + 1
                guard nextPage > page, nextPage <= pagination.lastPage else { break }
                page = nextPage
            }

            guard !Task.isCancelled, refreshRevision == cashPaymentInboxRevision else { return }
            pendingCashPaymentRequests = recovered.filter(Self.isAwaitingResolution)
            inboxStore?.replaceCashPaymentRequests(recovered)
            await resolveCashRequestCounterparties(
                currentUserId: currentUserId,
                revision: refreshRevision
            )
        } catch is CancellationError {
            return
        } catch {
            guard refreshRevision == cashPaymentInboxRevision else { return }
            // Every failure is reported and every trigger may retry, including a
            // 404. `routes/api.php:152-153` registers `GET
            // /me/cash-payment-requests` and gates it on `identity.verified`,
            // which refuses with 403 — and `ListCashPaymentRequestsController`
            // does no route-model binding, so it has no 404 of its own to throw.
            // A 404 on this path can therefore only be a deploy or proxy fault,
            // which is exactly the kind that clears itself; the flag that used to
            // latch on it disabled the receiver's only account-wide view of cash
            // waiting on them, silently, for the rest of the launch.
            cashPaymentErrorMessage = Self.messageUnlessIdentityGate(for: error)
        }
    }

    /// The identity 403 is a gate, not an error to print: the reactive handler
    /// (`.apiIdentityVerificationRequired`) raises the MyID sheet on its own,
    /// and the read-tier banner owns the standing explanation. Rendering this
    /// code as a red banner was the gate-as-error inconsistency (§2.2); since
    /// the read-tier ungate it can only occur against a pre-deploy server or on
    /// a genuine write.
    ///
    /// Not private: the settled half of this same screen has to speak with the
    /// one voice the open half does, and a second copy of the rule is how the
    /// two drift apart again.
    static func messageUnlessIdentityGate(for error: Error) -> String? {
        guard APIErrorPayload.from(error)?.code != "identity.verification_required" else {
            return nil
        }
        return ErrorMessageResolver.visibleMessage(for: error)
    }

    /// Binds this card to the app-wide adopted set. Called by the view with the
    /// live `AppState`, and it flushes what the card already holds into the store
    /// on the way in: the `.cashPaymentRequestsCreated` broadcast and this view's
    /// first `.task` race, and the loser must not be the badge.
    func attachInboxStore(_ store: CashPaymentRequestInboxStore?) {
        inboxStore = store
        guard let store, !pendingCashPaymentRequests.isEmpty else { return }
        store.adoptCashPaymentRequests(pendingCashPaymentRequests)
    }

    /// Takes in requests echoed by `POST /pay` so the new handover appears
    /// immediately, without waiting for the next server refresh. Re-adopting the
    /// same id replaces it rather than duplicating the row.
    ///
    /// Everything adopted goes straight through to the store as well, which is
    /// what makes the tab badge and this card two views of one set instead of two
    /// caches that agree only by luck.
    func adoptCashPaymentRequests(
        _ requests: [CashPaymentRequest],
        currentUserId: Int? = nil
    ) async {
        guard !requests.isEmpty else { return }
        cashPaymentInboxRevision &+= 1
        let adoptionRevision = cashPaymentInboxRevision

        var merged = pendingCashPaymentRequests
        for request in requests {
            if let index = merged.firstIndex(where: { $0.id == request.id }) {
                merged[index] = request
            } else {
                merged.append(request)
            }
        }
        // The card's whole claim is "pending". A handover that has already been
        // confirmed, cancelled, disputed or expired offers no action and must not
        // sit under that heading — but the store still needs it, because carrying
        // the terminal status is exactly how it leaves the badge count.
        pendingCashPaymentRequests = merged.filter(Self.isAwaitingResolution)
        inboxStore?.adoptCashPaymentRequests(requests)
        await resolveCashRequestCounterparties(
            currentUserId: currentUserId,
            revision: adoptionRevision
        )
    }

    /// Confirming cash is trust-critical: the row must say who handed it over.
    /// The payload only carries payer/receiver IDs, so resolve display names
    /// through the pair/group scope. Best-effort — a lookup failure just leaves
    /// the generic row title, never an error state.
    private func resolveCashRequestCounterparties(
        currentUserId: Int?,
        revision: UInt
    ) async {
        guard let currentUserId else {
            if revision == cashPaymentInboxRevision {
                cashRequestCounterpartyNames = [:]
            }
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
                if case .success(let pair) = await pairSnapshotRepository.fetchPair(id: scopeId) {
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

        guard !Task.isCancelled, revision == cashPaymentInboxRevision else { return }
        cashRequestCounterpartyNames = resolved
    }

    /// Exhaustive on purpose: a status the backend adds later must break this
    /// build rather than quietly decide for itself whether a handover is still
    /// live. An absent status is treated as live — dropping a row the app cannot
    /// classify would take away the receiver's only way to confirm it.
    private static func isAwaitingResolution(_ request: CashPaymentRequest) -> Bool {
        switch request.status {
        case .pending, .none:
            return true
        case .confirmed, .cancelled, .disputed, .expired:
            return false
        }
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

    /// `reason` is the actor's own words, carried on `.dispute` and on `.cancel`.
    /// Both endpoints validate it as `nullable|string|max:255` and store it as the
    /// row's `failure_reason`, which is the only thing the counterparty is ever
    /// told — there are no message routes. Without it the stored reason is the
    /// server's canned sentence for a dispute and blank for a cancel.
    /// Returns the server's own updated row, not just success.
    ///
    /// A confirm can succeed while applying less than the full amount, or
    /// nothing at all: `ConfirmCashPaymentRequestAction.php:72-113` clamps each
    /// allocation to the obligation's current remaining, reports the difference
    /// as `shortfall_amount`, and still saves CONFIRMED with a 200 — with
    /// `confirmed_payment_id` null when nothing could be applied. Discarding the
    /// response and announcing the *requested* amount as settled is how a
    /// receiver ends up told they were paid in full when they were not.
    @discardableResult
    func performCashPaymentRequestAction(
        _ action: CashPaymentRequestUserAction,
        requestID: Int,
        currentUserId: Int?,
        reason: String? = nil
    ) async -> CashPaymentRequest? {
        guard cashPaymentRequestActionID == nil, !isLoading else { return nil }
        guard let request = pendingCashPaymentRequests.first(where: { $0.id == requestID }),
              CashPaymentRequestActionSupport.availableActions(
                  for: request,
                  currentUserId: currentUserId
              ).contains(action) else {
            cashPaymentErrorMessage = "cash_request_action_unavailable".localized
            return nil
        }

        cashPaymentRequestActionID = requestID
        cashPaymentErrorMessage = nil
        defer { cashPaymentRequestActionID = nil }

        let endpoint: APIEndpoints.Path
        var body: Encodable?
        switch action {
        case .confirm:
            endpoint = .confirmCashPaymentRequest(id: requestID)
        case .dispute:
            endpoint = .disputeCashPaymentRequest(id: requestID)
            body = CashPaymentRequestDisputeBody(reason: reason)
        case .cancel:
            endpoint = .cancelCashPaymentRequest(id: requestID)
            body = CashPaymentRequestDisputeBody(reason: reason)
        }

        do {
            let response: CashPaymentRequestResponse = try await apiClient.request(
                endpoint,
                method: "POST",
                body: body
            )
            guard response.data.id == requestID else { throw APIError.decodingError }
            cashPaymentInboxRevision &+= 1
            pendingCashPaymentRequests.removeAll { $0.id == requestID }
            // The row leaves the card, but the store keeps it — now carrying the
            // terminal status the server just returned. That is what drops it out
            // of the badge count; deleting it locally instead would leave the
            // badge counting a handover that is already settled.
            inboxStore?.adoptCashPaymentRequests([response.data])
            Analytics.track("cash_payment_request_updated")
            AppHaptics.success()
            if action == .confirm, response.data.confirmedPaymentId != nil {
                // Only a confirm that actually applied money completes a loop —
                // this branch also serves .dispute/.cancel, and a confirm can
                // apply nothing (`confirmed_payment_id` null). Neither is a
                // moment to ask for five stars.
                ReviewPromptCoordinator.shared.noteCompletedLoop(.cashConfirmed)
            }
            return response.data
        } catch {
            // nil for the identity 403: the MyID sheet the reactive handler just
            // raised IS the response; a red banner underneath double-reports it.
            cashPaymentErrorMessage = Self.messageUnlessIdentityGate(for: error)
            Analytics.track("cash_payment_request_update_failed")
            AppHaptics.error()
            return nil
        }
    }

    /// Writes the ledger to a CSV on device. There is no export endpoint — dev
    /// @93c693a routes nothing under `/activity` — and there never needed to be:
    /// every column is already in the balance pages this view model holds.
    func exportActivity() async -> URL? {
        exportErrorMessage = nil

        // A refresh in flight is rebuilding the very pages the file is made of,
        // so exporting now would write a truncated ledger and call it complete.
        // Say to wait — and here the alert's Retry really does resolve it.
        guard !isLoading, !isLoadingMore else {
            exportErrorMessage = "activity_export_busy".localized
            return nil
        }

        // The tab shows one page at a time, but a file named "your activity"
        // that silently stops at row 20 is a quiet lie. Finish paging first, and
        // fail the export outright if a page is missing rather than hand over a
        // short file — that also makes the alert's Retry mean something again.
        if let failure = await drainRemainingPagesForExport() {
            exportErrorMessage = failure
            Analytics.track("activity_export_failed", properties: ["export_format": "csv"])
            return nil
        }

        guard !obligations.isEmpty else {
            exportErrorMessage = "activity_export_no_rows".localized
            return nil
        }

        do {
            let csv = ActivityCSVExportSupport.makeCSV(
                obligations: obligations,
                itemByObligationID: itemByObligationID,
                // The drain pages past the per-direction ceiling wherever the
                // server honours `before_id`, and `isTruncated` now survives only
                // where it does not — so the note is stamped on exactly the files
                // that really are short, and never on one holding every row.
                truncatedAtRowCap: isTruncated ? Self.serverRowCapPerDirection : nil,
                groupTitlesByScopeId: groupScopeTitlesForExport()
            )
            let destinationURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(ActivityCSVExportSupport.fileName(at: Date()))
            // Every counterparty, amount and due date in one plaintext file. tmp/ is
            // not encrypted past first unlock on its own, so ask for the class that
            // makes it unreadable whenever the device is locked.
            try Data(csv.utf8).write(to: destinationURL, options: [.atomic, .completeFileProtection])
            Analytics.track("activity_exported", properties: ["export_format": "csv"])
            return destinationURL
        } catch {
            // The only thing that throws here is the local file write, so this is a
            // `CocoaError` — never a URLError and never a cancellation. That rules
            // out `visibleMessage(for:)`, whose whole job is to answer nil for a
            // cancelled request: nil here would leave the tap doing nothing at all,
            // no alert and no share sheet, for a failure the person needs told
            // about. `readableMessage(for:)` is the explicit always-say-something
            // entry point and resolves this to the generic sentence, which no
            // longer blames the network. The paging failure above keeps
            // `visibleMessage` because that one really is a request and really can
            // be cancelled.
            exportErrorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("activity_export_failed", properties: ["export_format": "csv"])
            return nil
        }
    }

    /// What the app itself calls each GROUP scope in the ledger, keyed by group id.
    ///
    /// A group's title is the one authored string on a balance row that nothing
    /// masks: wepay app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:219-222
    /// returns `group_title` verbatim, and the row carries no `owner_id` for the
    /// client to mask it against, so `MeBalanceItem` can only strip a sentinel.
    /// `AppGroup` *does* have the owner and already renders a blocked owner's group
    /// as "Group #12" (`Models/Group.swift:97-104`); `GroupTitleCache` is where
    /// `GroupsViewModel` and `GroupDetailViewModel` deposit those resolved titles.
    /// Reading it here means the exported file says what the Groups tab says,
    /// instead of writing an authored title the app has already redacted on screen
    /// into a document that leaves the app and never gets corrected.
    ///
    /// Resolved on this side rather than inside `makeCSV` because the cache is
    /// `@MainActor` (`Features/Groups/GroupSnapshotRepository.swift:8-9`) while the
    /// CSV builder is a pure non-isolated function the tests drive directly. A cold
    /// cache yields an empty map, which the builder treats as "no better answer
    /// than the row's own title" — never as "hide it".
    private func groupScopeTitlesForExport() -> [Int: String] {
        var titles: [Int: String] = [:]
        for item in itemByObligationID.values {
            guard item.scopeType == .group,
                  let scopeId = item.scopeId,
                  titles[scopeId] == nil,
                  let cached = GroupTitleCache.title(for: scopeId) else { continue }
            titles[scopeId] = cached
        }
        return titles
    }

    /// Pages until both directions are exhausted, returning the first failure
    /// message if one turns up. Borrows `isLoadingMore` so a scroll-driven
    /// `loadMore()` cannot interleave and append the same pages twice.
    private func drainRemainingPagesForExport() async -> String? {
        guard !isLoading, !isLoadingMore else { return nil }
        isLoadingMore = true
        defer { isLoadingMore = false }

        var sweeps = 0
        while hasMoreByType.values.contains(true), sweeps < exportMaxPageSweeps {
            sweeps += 1
            let collectedErrors = await fetchNextPages(forceRefresh: false)
            if let firstError = BalanceType.allCases.compactMap({ collectedErrors[$0] }).first {
                return firstError
            }
        }
        return nil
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
        // A seeded snapshot is a resolved state by definition — except the one that
        // is deliberately posing as still-loading for the loading screenshot.
        self.hasCompletedInitialLoad = !isLoading
    }
}
#endif
