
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
    
    let groupId: Int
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
    
    func addMembers(userIds: [Int]) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true

        do {
            let body = ["user_ids": userIds]
            try await apiClient.requestVoid(.addGroupMembers(groupId: groupId), method: "POST", body: body)
            await fetchGroupDetails()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            return false
        }
    }
    
    func leaveGroup() async -> Bool {
        guard !isLoading else { return false }
        isLoading = true

        do {
            try await apiClient.requestVoid(.leaveGroup(groupId: groupId), method: "POST")
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }

    func archiveGroup() async -> Bool {
        guard !isLoading else { return false }
        isLoading = true

        do {
            try await apiClient.requestVoid(.archiveGroup(groupId: groupId), method: "POST")
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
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
                errorMessage = ErrorMessageResolver.readableMessage(for: error)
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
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

        var detailsById: [Int: Expense] = [:]

        await withTaskGroup(of: (Int, Expense?).self) { group in
            for summary in candidates {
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

    private func fetchAllGroupBundles() async throws -> [ExpenseBundle] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: BundleListResponse = try await apiClient.request(
                .listBundles(groupId: groupId, page: page, perPage: perPage)
            )
            return PaginationSupport.Page(items: response.data)
        }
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
