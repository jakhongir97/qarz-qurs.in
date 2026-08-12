
import Foundation
import Swift

@MainActor
class GroupDetailViewModel: ObservableObject {
    @Published var group: AppGroup?
    @Published var members: [GroupMember] = []
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var bundles: [ExpenseBundle] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`, always set from the SAME error the
    /// sentence came from. Contract §1 keys the recovery affordance off the HTTP
    /// status: the detail banner must not offer Retry on a 403 (the user is simply
    /// not in this group) or during a 429's window.
    @Published private(set) var errorPayload: APIErrorPayload?
    /// §11.4: whether the rename/remove entry points may render at all.
    ///
    /// Starts OPEN, off `manageRoutesAreDeployed`, now that both routes are
    /// deployed; `markManageUnavailableIfRouteMissing` latches it closed for
    /// this screen only if a server still answers 405 to the rename.
    @Published private(set) var manageIsUnavailable = !GroupDetailViewModel.manageRoutesAreDeployed
    /// Per-row refusals from the most recent `addMembers` call. They arrive inside a
    /// **200** (AddGroupMemberAction.php:78-95), so they cannot travel out on the
    /// thrown-error path and need a channel of their own — otherwise a batch where
    /// every row was rejected is indistinguishable from a clean success.
    @Published private(set) var lastAddMemberFailures: [FailedMember] = []

    /// Whether `PATCH /groups/{group}` and `DELETE /groups/{group}/members/{user}`
    /// exist on the server this build talks to. They now do, so the manage entry
    /// points render for owners and admins.
    ///
    /// This was `false` for as long as neither route was deployed anywhere. Both
    /// shipped with §0.0.20, and §0.0.22 then moved them — with `POST
    /// /groups/{group}/leave` — off the MyID gate onto the phone-only tier, which
    /// is itself proof they exist: a route cannot change tier without being
    /// mounted. Probed on dev and prod 2026-08-13: `PATCH /groups/1` and `DELETE
    /// /groups/1/members/2` both answer 401 unauthenticated, where PATCH was a
    /// live 405 the day before.
    ///
    /// It stays a client constant rather than a `/enums` `features` flag — that
    /// list carries payments, consolidation and export only, and adding a fourth
    /// entry needs the same deploy that shipped the routes.
    static let manageRoutesAreDeployed = true

    let groupId: Int
    /// Whether one of this screen's mutating commands (add members, leave, archive)
    /// is already running.
    ///
    /// They used to gate on `isLoading`, which is the READ's flag: the group
    /// refresh — snapshot, members, then expenses+debts+bundles, with the expenses
    /// paged — holds it for as long as it runs, and it re-fires on appear, on scene
    /// activation and on pull-to-refresh. A leave tapped inside that window was
    /// dropped before the request was ever issued, and the caller reported the
    /// generic failure sentence for a `POST /groups/{id}/leave` that never happened.
    /// Commands only ever have to exclude each other.
    private var isCommandInFlight = false
    private var realtimeObserver: RealtimeScopeObserver?
    private let refreshGate = RealtimeRefreshGate()
    let realtimeRefreshDebounceNanoseconds: UInt64
    var onRealtimeRefreshOverride: ((ScopeUpdatedEvent) async -> Void)?
    private let apiClient: APIClient
    private let pageSize = 40
    private let maxPages = 20
    
    init(
        groupId: Int,
        apiClient: APIClient = .shared,
        realtimeRefreshDebounceNanoseconds: UInt64 = 300_000_000
    ) {
        self.groupId = groupId
        self.apiClient = apiClient
        self.realtimeRefreshDebounceNanoseconds = realtimeRefreshDebounceNanoseconds
        self.realtimeObserver = RealtimeScopeObserver(
            scopeType: .group,
            scopeId: groupId,
            debounceNanoseconds: realtimeRefreshDebounceNanoseconds
        ) { [weak self] event in
            await self?.handleRealtimeEvent(event)
        }
    }

    deinit {
        realtimeObserver = nil
    }

    /// Drops a failure the user has already been shown and acknowledged.
    ///
    /// `errorMessage` is one slot shared by the load and by the mutating actions
    /// (add members, leave, archive). The group chat now keeps the load failure on
    /// screen even when the timeline already has bubbles — otherwise a stale ledger
    /// reads as a current one — so an action failure that was already answered in its
    /// own alert has to be cleared, or it lingers as a pinned banner over money it
    /// says nothing about. Both fields go together: a payload outliving its sentence
    /// would hand the next banner some earlier failure's recovery grammar.
    func clearError() {
        errorMessage = nil
        errorPayload = nil
    }
    
    /// Returns whether anybody actually joined. The batch endpoint answers 200 with
    /// `{ added: [...], failed: [{ user_id, message, code }] }`
    /// (AddGroupMemberAction.php:78-95), so "the request did not throw" is NOT the
    /// same question as "the people are in the group": a batch in which every row hit
    /// `group.member_already_exists` used to return true here and dismiss the picker
    /// on a no-op.
    func addMembers(userIds: [Int]) async -> Bool {
        guard !isCommandInFlight else { return false }
        isCommandInFlight = true
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        lastAddMemberFailures = []

        do {
            let body = ["user_ids": userIds]
            let response: AddedMembersResponse = try await apiClient.request(
                .addGroupMembers(groupId: groupId),
                method: "POST",
                body: body
            )
            let addedCount = response.data.added.count
            let failures = response.data.failed

            await fetchGroupDetails()
            // Written after the refresh on purpose: `fetchGroupDetails` clears both
            // error fields on entry, so anything set before it would be wiped.
            lastAddMemberFailures = failures
            isLoading = false
            isCommandInFlight = false

            guard addedCount > 0 || failures.isEmpty else {
                errorMessage = Self.addMemberFailureMessage(for: failures)
                // The refusal arrived inside a 200, so there is no HTTP status for the
                // banner to key a recovery affordance off — and retrying an "already a
                // member" row would only earn the same answer.
                errorPayload = nil
                return false
            }
            return true
        } catch {
            isLoading = false
            isCommandInFlight = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }

    /// Localizes each refused row off its machine `code` — contract §1, through the
    /// same table the thrown-error path uses — and never off the server's English
    /// `message`. Identical reasons collapse to one line: three copies of "already a
    /// member" say nothing the first copy did not.
    static func addMemberFailureMessage(for failures: [FailedMember]) -> String {
        var lines: [String] = []
        for failure in failures {
            let line = ErrorMessageResolver.readableMessage(forServerCode: failure.code)
            if !lines.contains(line) {
                lines.append(line)
            }
        }
        return lines.isEmpty ? ErrorMessageResolver.fallbackMessage : lines.joined(separator: "\n")
    }

    func leaveGroup() async -> Bool {
        guard !isCommandInFlight else { return false }
        isCommandInFlight = true
        isLoading = true
        // Cleared on entry and written in the catch, the way `fetchGroupDetails` and
        // the sibling list view models do it. Both catches used to set nothing at all,
        // so a refused leave (the owner-with-members case GroupPolicy::leave blocks)
        // left the caller with whatever sentence happened to be sitting there — or,
        // when there was none, with a silent no-op.
        errorMessage = nil
        errorPayload = nil

        do {
            try await apiClient.requestVoid(.leaveGroup(groupId: groupId), method: "POST")
            isLoading = false
            isCommandInFlight = false
            return true
        } catch {
            isLoading = false
            isCommandInFlight = false
            // Both fields come from the SAME error: a payload that outlived its
            // sentence would hand the banner some earlier failure's recovery grammar.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }

    func archiveGroup() async -> Bool {
        guard !isCommandInFlight else { return false }
        isCommandInFlight = true
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            try await apiClient.requestVoid(.archiveGroup(groupId: groupId), method: "POST")
            isLoading = false
            isCommandInFlight = false
            return true
        } catch {
            isLoading = false
            isCommandInFlight = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }

    
    /// §11.4: owner/admin rename (backend §9.3). The new name enters the same
    /// reactive moderation surface as the created one — reportable, masked by
    /// the block presenter — so no client-side filter runs here.
    func renameGroup(to name: String) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        do {
            try await apiClient.requestVoid(
                .updateGroup(id: groupId),
                method: "PATCH",
                body: ["name": trimmed]
            )
            await fetchGroupDetails()
            return true
        } catch {
            if markManageUnavailableIfRouteMissing(error) {
                errorMessage = "group_manage_unavailable".localized
            } else {
                errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            }
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }

    /// The outcome of a removal attempt, because its three endings render
    /// three different ways: success refreshes, the 409 is an ANSWER shown
    /// calmly under the row it answers, and everything else is a failure.
    enum MemberRemovalOutcome: Equatable {
        case removed
        case refused(explanation: String)
        case failed(message: String)
    }

    /// §11.4: member removal, allowed only with zero open obligations in the
    /// group. Only `group.member_has_obligations` resolves to the calm
    /// explanation ("Aktiv qarzlari bor — avval yoping"); a network failure must
    /// never be dressed in that authoritative voice.
    ///
    /// The 404 is an ANSWER too, not a missing route: §0.0.20 says a user who is
    /// not in the group "404s at the router", so this is the roster row that went
    /// stale between the fetch and the long press — the member left on their own
    /// while the screen was open. It reads as an outcome ("they are no longer in
    /// this group"), and the refresh underneath it makes the roster agree.
    func removeMember(userId: Int) async -> MemberRemovalOutcome {
        do {
            try await apiClient.requestVoid(
                .removeGroupMember(groupId: groupId, userId: userId),
                method: "DELETE"
            )
            await fetchGroupDetails()
            return .removed
        } catch {
            if case APIError.serverError(let payload) = error,
               payload.code == "group.member_has_obligations" {
                return .refused(
                    explanation: ErrorMessageResolver.visibleMessage(for: error)
                        ?? ErrorMessageResolver.fallbackMessage
                )
            }
            if case APIError.serverError(let payload) = error, payload.status == 404 {
                await fetchGroupDetails()
                return .refused(explanation: "group_member_already_left".localized)
            }
            return .failed(
                message: ErrorMessageResolver.visibleMessage(for: error)
                    ?? ErrorMessageResolver.fallbackMessage
            )
        }
    }

    /// §11.4's availability latch, the second line of defence behind
    /// `manageRoutesAreDeployed`: 405 is rename's "route not deployed" answer —
    /// PATCH on a URI that already exists for GET, which is what an older server
    /// answers.
    ///
    /// Rename only, and 405 only. 404 used to count as well, for removal, back
    /// when the member sub-route existed nowhere; now that both routes are
    /// deployed a 404 has a documented meaning on each of them — the group is
    /// gone on rename, the member is not in it on removal — and latching the
    /// whole manage UI off for one of those would tell the owner a live feature
    /// is unavailable.
    ///
    /// It is deliberately NOT the thing deciding whether the controls render:
    /// this view model is a per-push `@StateObject`, so the latch is forgotten
    /// the moment the info screen is popped and cannot outlive the load that
    /// produced it.
    private func markManageUnavailableIfRouteMissing(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error,
              payload.status == 405 else {
            return false
        }
        manageIsUnavailable = true
        return true
    }

    func fetchGroupDetails() async {
        await refreshGate.run(
            onStart: {
                isLoading = true
                errorMessage = nil
                errorPayload = nil
            },
            onFinish: {
                isLoading = false
            }
        ) {
            do {
                let snapshot = try await fetchGroupSnapshot()
                await fetchMembers(fallbackMembers: snapshot.members ?? [])
                async let expensesTask: Void = fetchExpenses()
                async let debtsTask: Void = fetchDebts()
                async let bundlesTask: Void = fetchBundles()
                _ = await (expensesTask, debtsTask, bundlesTask)
            } catch {
                errorMessage = ErrorMessageResolver.visibleMessage(for: error)
                errorPayload = APIErrorPayload.from(error)
            }
        }
    }
    
    func fetchExpenses() async {
        do {
            let summaries = try await fetchAllGroupExpenses()
            self.expenses = await enrichExpensesIfNeeded(summaries)
        } catch {
            recordSectionFailure(error, section: "expenses")
        }
    }

    func fetchDebts() async {
        do {
            self.debts = try await fetchAllGroupDebts()
        } catch {
            recordSectionFailure(error, section: "debts")
        }
    }

    func fetchBundles() async {
        do {
            self.bundles = try await fetchAllGroupBundles()
        } catch {
            recordSectionFailure(error, section: "bundles")
        }
    }

    /// A section that failed silently drops transactions out of the timeline,
    /// which in a debt ledger reads as "your debts are gone". The first
    /// failure surfaces; later ones do not overwrite it.
    private func recordSectionFailure(_ error: Error, section: String) {
#if DEBUG
        print("Failed to fetch \(section): \(error)")
#endif
        guard !isTransientCancellation(error) else { return }
        if errorMessage == nil {
            // Both fields are written in the same branch, from the same error:
            // a payload that outlived the sentence it belongs to would hand the
            // banner some earlier failure's recovery grammar.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
        }
    }

    /// A superseded refresh is not a failure the user should read about.
    private func isTransientCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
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
            await fetchGroupDetails()
        }
    }

    private func refreshRealtimeSegments(_ segments: Set<RealtimeRefreshSegment>) async {
        let groupSnapshotTask: Task<AppGroup?, Never>? = segments.contains(.scopeSnapshot)
            ? Task { [weak self] in
                guard let self else { return nil }
                return await self.refreshGroupSnapshot()
            }
            : nil

        await withTaskGroup(of: Void.self) { group in
            if segments.contains(.members) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    let fallbackMembers = await groupSnapshotTask?.value?.members ?? []
                    await self.fetchMembers(fallbackMembers: fallbackMembers)
                }
            }
            if segments.contains(.expenses) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    await self.fetchExpenses()
                }
            }
            if segments.contains(.debts) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    await self.fetchDebts()
                }
            }
            if segments.contains(.bundles) {
                group.addTask { [weak self] in
                    guard let self else { return }
                    await self.fetchBundles()
                }
            }
        }

        if let groupSnapshotTask {
            _ = await groupSnapshotTask.value
        }
    }

    private func fetchGroupSnapshot() async throws -> AppGroup {
        let groupResponse: GroupResponse = try await apiClient.request(.group(id: groupId))
        let snapshot = groupResponse.data
        group = snapshot
        // Remembering the name means the next push from any named row opens
        // with the real title instead of the generic "Group".
        GroupTitleCache.record(snapshot)
        return snapshot
    }

    private func refreshGroupSnapshot() async -> AppGroup? {
        do {
            return try await fetchGroupSnapshot()
        } catch {
#if DEBUG
            print("Failed to refresh group snapshot: \(error)")
#endif
            return group
        }
    }

    private func fetchMembers(fallbackMembers: [GroupMember]) async {
        do {
            let membersResponse: GroupMemberListResponse = try await apiClient.request(.groupMembers(groupId: groupId))
            members = mergedMembers(primary: membersResponse.data, fallback: fallbackMembers)
        } catch {
            if members.isEmpty, !fallbackMembers.isEmpty {
                members = fallbackMembers
            }
#if DEBUG
            print("Failed to fetch group members: \(error)")
#endif
        }
    }

    typealias RealtimeRefreshPlan = RealtimeDetailRefreshPlan

    static func refreshPlan(for rawEntityType: String?) -> RealtimeRefreshPlan {
        RealtimeRefreshSupport.detailRefreshPlan(
            for: .group,
            rawEntityType: rawEntityType
        )
    }

    private func enrichExpensesIfNeeded(_ summaries: [Expense]) async -> [Expense] {
        let candidates = summaries.filter(needsExpenseDetails)
        guard !candidates.isEmpty else { return summaries }

        // The list payload carries neither participants nor obligations, so EVERY
        // row is a candidate and the timeline below waits on all of them. Unbounded,
        // opening a busy group fired hundreds of requests at once and the chat stayed
        // empty until the slowest returned. Batched like the two list hydrations
        // (GroupsViewModel/PairsViewModel), a little tighter because this one blocks.
        let batchSize = 6
        var detailsById: [Int: Expense] = [:]

        for start in stride(from: 0, to: candidates.count, by: batchSize) {
            let end = min(start + batchSize, candidates.count)
            let batch = Array(candidates[start..<end])

            await withTaskGroup(of: (Int, Expense?).self) { group in
                for summary in batch {
                    let expenseId = summary.id
                    let groupId = self.groupId
                    group.addTask {
                        do {
                            let response: GroupExpensePayloadResponse = try await self.apiClient.request(
                                .expense(groupId: groupId, expenseId: expenseId)
                            )
                            return (expenseId, response.data)
                        } catch {
#if DEBUG
                            print("Failed to fetch expense detail \(expenseId): \(error)")
#endif
                            return (expenseId, nil)
                        }
                    }
                }

                for await (expenseId, detail) in group {
                    if let detail {
                        detailsById[expenseId] = detail
                    }
                }
            }
        }

        return summaries.map { summary in
            detailsById[summary.id] ?? summary
        }
    }

    private func fetchAllGroupExpenses() async throws -> [Expense] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: ExpenseListResponse = try await apiClient.request(
                .listExpenses(groupId: groupId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    private func fetchAllGroupDebts() async throws -> [Debt] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: DebtListResponse = try await apiClient.request(
                .listDebts(groupId: groupId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    // The bundle list is unpaginated. `ListGroupExpenseBundlesAction` answers a bare
    // `data` array — no `pagination` node, and `page` / `per_page` are not even read
    // — so driving it through `PaginationSupport.collectAllPages` bought a second,
    // identical GET the moment a group reached 40 bundles: with no pagination to
    // consult, `resolveHasMore` reads "came back full" as "there is more", and the
    // duplicate rows were then discarded by `appendUnique`. One call, like the three
    // pair-scoped lists. `fetchAllGroupExpenses`/`fetchAllGroupDebts` stay paged —
    // those routes do return `pagination`.
    private func fetchAllGroupBundles() async throws -> [ExpenseBundle] {
        let response: BundleListResponse = try await apiClient.request(
            .listBundles(groupId: groupId)
        )
        return response.data
    }

    private func needsExpenseDetails(_ expense: Expense) -> Bool {
        let hasParticipants = !(expense.participants?.isEmpty ?? true)
        let hasObligations = !(expense.obligations?.isEmpty ?? true)

        if !hasParticipants {
            return true
        }

        if expense.status != .draft && !hasObligations {
            return true
        }

        return false
    }

    private func mergedMembers(primary: [GroupMember], fallback: [GroupMember]) -> [GroupMember] {
        guard !fallback.isEmpty else { return primary }

        let fallbackById = Dictionary(uniqueKeysWithValues: fallback.map { ($0.userId, $0) })
        let primaryIds = Set(primary.map(\.userId))

        var merged: [GroupMember] = primary.map { member in
            guard let fallbackMember = fallbackById[member.userId] else {
                return member
            }
            return richerNamedMember(member, fallbackMember)
        }

        for fallbackMember in fallback where !primaryIds.contains(fallbackMember.userId) {
            merged.append(fallbackMember)
        }

        return merged.sorted { $0.userId < $1.userId }
    }

    private func richerNamedMember(_ lhs: GroupMember, _ rhs: GroupMember) -> GroupMember {
        let lhsScore = nameScore(lhs.resolvedFullName)
        let rhsScore = nameScore(rhs.resolvedFullName)
        return rhsScore > lhsScore ? rhs : lhs
    }

    private func nameScore(_ raw: String?) -> Int {
        guard let raw else { return 0 }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        let words = trimmed.split(whereSeparator: \.isWhitespace).count
        return words * 1000 + trimmed.count
    }
}

#if DEBUG
extension GroupDetailViewModel {
    func applyDebugSnapshot(
        group: AppGroup? = nil,
        members: [GroupMember] = [],
        expenses: [Expense] = [],
        debts: [Debt] = [],
        bundles: [ExpenseBundle] = [],
        isLoading: Bool = false,
        errorMessage: String? = nil
    ) {
        self.group = group
        self.members = members
        self.expenses = expenses
        self.debts = debts
        self.bundles = bundles
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        // A seeded sentence never came from a server, so it carries no status —
        // leaving a real payload behind would give it someone else's recovery.
        self.errorPayload = nil
        // Same reasoning for the batch's per-row refusals: a fixture never made the
        // call that produced them.
        self.lastAddMemberFailures = []
    }
}
#endif

private struct GroupExpensePayloadResponse: Decodable {
    let data: Expense

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(Expense.self, forKey: .data)
        } else {
            data = try Expense(from: decoder)
        }
    }
}
