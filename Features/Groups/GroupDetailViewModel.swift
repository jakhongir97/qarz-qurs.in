
import Foundation
import Swift
import Combine

@MainActor
class GroupDetailViewModel: ObservableObject {
    @Published var group: AppGroup?
    @Published var members: [GroupMember] = []
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var bundles: [ExpenseBundle] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    let groupId: Int
    private var realtimeScopeUpdatedCancellable: AnyCancellable?
    private var realtimeRefreshTask: Task<Void, Never>?
    private var isFetchingDetails = false
    private var hasQueuedDetailsRefresh = false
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
        observeRealtimeScopeUpdates()
    }

    deinit {
        realtimeRefreshTask?.cancel()
    }
    
    func addMembers(userIds: [Int]) async -> Bool {
        isLoading = true
        
        do {
            let body = ["user_ids": userIds]
            try await apiClient.requestVoid(.addGroupMembers(groupId: groupId), method: "POST", body: body)
            await fetchGroupDetails()
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }
    
    func leaveGroup() async -> Bool {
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
        if isFetchingDetails {
            hasQueuedDetailsRefresh = true
            return
        }

        repeat {
            hasQueuedDetailsRefresh = false
            isFetchingDetails = true
            isLoading = true
            errorMessage = nil

            do {
                let snapshot = try await fetchGroupSnapshot()
                await fetchMembers(fallbackMembers: snapshot.members ?? [])
                async let expensesTask: Void = fetchExpenses()
                async let debtsTask: Void = fetchDebts()
                async let bundlesTask: Void = fetchBundles()
                _ = await (expensesTask, debtsTask, bundlesTask)
            } catch {
                errorMessage = error.localizedDescription
            }

            isLoading = false
            isFetchingDetails = false
        } while hasQueuedDetailsRefresh
    }
    
    func fetchExpenses() async {
        do {
            let summaries = try await fetchAllGroupExpenses()
            self.expenses = await enrichExpensesIfNeeded(summaries)
        } catch {
            print("Failed to fetch expenses: \(error)")
        }
    }
    
    func fetchDebts() async {
        do {
            self.debts = try await fetchAllGroupDebts()
        } catch {
            print("Failed to fetch debts: \(error)")
        }
    }
    
    func fetchBundles() async {
        do {
            self.bundles = try await fetchAllGroupBundles()
        } catch {
            print("Failed to fetch bundles: \(error)")
        }
    }

    private func observeRealtimeScopeUpdates() {
        let groupId = self.groupId

        realtimeScopeUpdatedCancellable = NotificationCenter.default
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { event in
                event.scopeType == .group && event.scopeId == groupId
            }
            .sink { [weak self] event in
                self?.scheduleRealtimeRefresh(for: event)
            }
    }

    private func scheduleRealtimeRefresh(for event: ScopeUpdatedEvent) {
        realtimeRefreshTask?.cancel()
        realtimeRefreshTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await Task.sleep(nanoseconds: realtimeRefreshDebounceNanoseconds)
            } catch {
                return
            }
            if Task.isCancelled { return }
            if let onRealtimeRefreshOverride {
                await onRealtimeRefreshOverride(event)
                return
            }
            await refreshForRealtimeEvent(event)
        }
    }

    private func refreshForRealtimeEvent(_ event: ScopeUpdatedEvent) async {
        switch Self.refreshPlan(for: event.entityType) {
        case .groupAndExpenses:
            async let groupTask: AppGroup? = refreshGroupSnapshot()
            async let expensesTask: Void = fetchExpenses()
            _ = await (groupTask, expensesTask)
        case .groupAndDebts:
            async let groupTask: AppGroup? = refreshGroupSnapshot()
            async let debtsTask: Void = fetchDebts()
            _ = await (groupTask, debtsTask)
        case .groupAndBundles:
            async let groupTask: AppGroup? = refreshGroupSnapshot()
            async let bundlesTask: Void = fetchBundles()
            _ = await (groupTask, bundlesTask)
        case .groupAndMembers:
            let fallbackMembers = await refreshGroupSnapshot()?.members ?? []
            await fetchMembers(fallbackMembers: fallbackMembers)
        case .fullReload:
            await fetchGroupDetails()
        }
    }

    private func fetchGroupSnapshot() async throws -> AppGroup {
        let groupResponse: GroupResponse = try await apiClient.request(.group(id: groupId))
        let snapshot = groupResponse.data
        group = snapshot
        return snapshot
    }

    private func refreshGroupSnapshot() async -> AppGroup? {
        do {
            return try await fetchGroupSnapshot()
        } catch {
            print("Failed to refresh group snapshot: \(error)")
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
            print("Failed to fetch group members: \(error)")
        }
    }

    enum RealtimeRefreshPlan: Equatable {
        case groupAndExpenses
        case groupAndDebts
        case groupAndBundles
        case groupAndMembers
        case fullReload
    }

    static func refreshPlan(for rawEntityType: String?) -> RealtimeRefreshPlan {
        guard let rawEntityType else { return .fullReload }
        let normalized = rawEntityType
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !normalized.isEmpty else { return .fullReload }

        if normalized.contains("expense_bundle") || normalized.contains("bundle") {
            return .groupAndBundles
        }
        if normalized.contains("expense") {
            return .groupAndExpenses
        }
        if normalized.contains("debt") {
            return .groupAndDebts
        }
        if normalized.contains("member") || normalized.contains("user") {
            return .groupAndMembers
        }
        if normalized.contains("group") {
            return .groupAndMembers
        }
        return .fullReload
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
                        print("Failed to fetch expense detail \(expenseId): \(error)")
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
        var merged: [Expense] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: ExpenseListResponse = try await apiClient.request(
                .listExpenses(groupId: groupId, page: page, perPage: pageSize)
            )
            let appendedCount = PaginationSupport.appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = PaginationSupport.resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page,
                pageSize: pageSize
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func fetchAllGroupDebts() async throws -> [Debt] {
        var merged: [Debt] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: DebtListResponse = try await apiClient.request(
                .listDebts(groupId: groupId, page: page, perPage: pageSize)
            )
            let appendedCount = PaginationSupport.appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = PaginationSupport.resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page,
                pageSize: pageSize
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func fetchAllGroupBundles() async throws -> [ExpenseBundle] {
        var merged: [ExpenseBundle] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: BundleListResponse = try await apiClient.request(
                .listBundles(groupId: groupId, page: page, perPage: pageSize)
            )
            let appendedCount = PaginationSupport.appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = PaginationSupport.resolveHasMore(
                pagination: nil,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page,
                pageSize: pageSize
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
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
