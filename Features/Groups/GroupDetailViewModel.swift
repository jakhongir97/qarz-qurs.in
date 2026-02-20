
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
    
    init(groupId: Int) {
        self.groupId = groupId
        observeRealtimeScopeUpdates()
    }
    
    func addMembers(userIds: [Int]) async -> Bool {
        isLoading = true
        
        do {
            let body = ["user_ids": userIds]
            try await APIClient.shared.requestVoid(.addGroupMembers(groupId: groupId), method: "POST", body: body)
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
            try await APIClient.shared.requestVoid(.leaveGroup(groupId: groupId), method: "POST")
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
            try await APIClient.shared.requestVoid(.archiveGroup(groupId: groupId), method: "POST")
            isLoading = false
            return true
        } catch {
            isLoading = false
            return false
        }
    }
    
    
    func fetchGroupDetails() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Fetch group info
            let groupResponse: GroupResponse = try await APIClient.shared.request(.group(id: groupId))
            self.group = groupResponse.data
            
            // Fetch members
            let membersResponse: GroupMemberListResponse = try await APIClient.shared.request(.groupMembers(groupId: groupId))
            self.members = mergedMembers(
                primary: membersResponse.data,
                fallback: groupResponse.data.members ?? []
            )
            
            // Fetch expenses
            await fetchExpenses()
            
            // Fetch debts
            await fetchDebts()
            
            // Fetch bundles
            await fetchBundles()
            
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }
    
    func fetchExpenses() async {
        do {
            let response: ExpenseListResponse = try await APIClient.shared.request(.listExpenses(groupId: groupId))
            self.expenses = await enrichExpensesIfNeeded(response.data)
        } catch {
            print("Failed to fetch expenses: \(error)")
        }
    }
    
    func fetchDebts() async {
        do {
            let response: DebtListResponse = try await APIClient.shared.request(.listDebts(groupId: groupId))
            self.debts = response.data
        } catch {
            print("Failed to fetch debts: \(error)")
        }
    }
    
    func fetchBundles() async {
        do {
            let response: BundleListResponse = try await APIClient.shared.request(.listBundles(groupId: groupId))
            self.bundles = response.data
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
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.fetchGroupDetails()
                }
            }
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
                        let response: GroupExpensePayloadResponse = try await APIClient.shared.request(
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
