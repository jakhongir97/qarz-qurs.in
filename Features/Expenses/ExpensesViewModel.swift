import Foundation
import Swift

@MainActor
class ExpensesViewModel: ObservableObject {
    @Published var expenses: [Expense] = []
    @Published var selectedExpense: Expense?
    @Published var payments: [ExpensePayment] = []
    @Published var lastPaymentResult: PayExecutionResult?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let scope: ScopeContext

    init(scope: ScopeContext) {
        self.scope = scope
    }

    func fetchExpenses() async {
        isLoading = true
        errorMessage = nil

        do {
            let response: ExpenseListResponse = try await APIClient.shared.request(listEndpoint())
            self.expenses = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func fetchExpenseDetails(expenseId: Int) async {
        isLoading = true

        do {
            let response: APIResponse<Expense> = try await APIClient.shared.request(detailEndpoint(expenseId: expenseId))
            self.selectedExpense = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func finalizeExpense(expenseId: Int) async -> Bool {
        isLoading = true

        do {
            try await APIClient.shared.requestVoid(finalizeEndpoint(expenseId: expenseId), method: "POST")
            await fetchExpenses()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func closeExpense(expenseId: Int) async -> Bool {
        isLoading = true

        do {
            try await APIClient.shared.requestVoid(closeEndpoint(expenseId: expenseId), method: "POST")
            await fetchExpenseDetails(expenseId: expenseId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func fetchExpensePayments(expenseId: Int) async {
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<[ExpensePayment]> = try await APIClient.shared.request(paymentsEndpoint(expenseId: expenseId))
            self.payments = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func payExpense(expenseId: Int, amount: String) async -> Bool {
        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: amount) ?? 0
        guard sanitizedAmount > 0 else {
            errorMessage = "Enter a valid amount"
            return false
        }

        isLoading = true

        do {
            let request = PayExecuteRequest(
                amount: sanitizedAmount,
                mode: .target,
                target: PayTarget(sourceType: .expense, sourceId: expenseId),
                idempotencyKey: nil
            )

            let response: APIResponse<PayExecutionResult> = try await APIClient.shared.request(payExecuteEndpoint(), method: "POST", body: request)
            lastPaymentResult = response.data
            await fetchExpenseDetails(expenseId: expenseId)
            await fetchExpensePayments(expenseId: expenseId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func createExpense(title: String, amount: String, splitType: SplitType, participants: [Int], bundleId: Int? = nil) async -> Bool {
        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: amount) ?? 0
        guard !title.isEmpty, sanitizedAmount > 0 else {
            errorMessage = "Title and Amount are required"
            return false
        }

        if case .group = scope, participants.isEmpty {
            errorMessage = "Select at least one participant"
            return false
        }

        isLoading = true
        errorMessage = nil

        do {
            switch scope {
            case .group(let groupId):
                let request = buildGroupExpenseRequest(
                    title: title,
                    amount: sanitizedAmount,
                    splitType: splitType,
                    participants: participants,
                    bundleId: bundleId
                )
                try await APIClient.shared.requestVoid(.createExpense(groupId: groupId), method: "POST", body: request)
            case .pair(let pairId):
                let request = try await buildPairExpenseRequest(
                    pairId: pairId,
                    title: title,
                    amount: sanitizedAmount,
                    splitType: splitType
                )
                try await APIClient.shared.requestVoid(.createPairExpense(pairId: pairId), method: "POST", body: request)
            }

            isLoading = false
            await fetchExpenses()
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func listEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .listExpenses(groupId: groupId)
        case .pair(let pairId):
            return .listPairExpenses(pairId: pairId)
        }
    }

    private func detailEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .expense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .pairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func finalizeEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .finalizeExpense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .finalizePairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func closeEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .closeExpense(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .closePairExpense(pairId: pairId, expenseId: expenseId)
        }
    }

    private func paymentsEndpoint(expenseId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .expensePayments(groupId: groupId, expenseId: expenseId)
        case .pair(let pairId):
            return .pairExpensePayments(pairId: pairId, expenseId: expenseId)
        }
    }

    private func payExecuteEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .groupPayExecute(groupId: groupId)
        case .pair(let pairId):
            return .pairPayExecute(pairId: pairId)
        }
    }

    private func buildGroupExpenseRequest(title: String, amount: Int, splitType: SplitType, participants: [Int], bundleId: Int?) -> Encodable {
        if splitType == .custom {
            let shares = distributeAmount(amount, across: participants)
            let shareParticipants = shares.map {
                ExpenseShareParticipant(
                    userId: $0.key,
                    shareAmount: MoneyCodec.decimalString(fromMinorUnits: $0.value)
                )
            }
            return CreateExpenseCustomRequest(
                title: title,
                note: nil,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: amount),
                splitType: splitType.rawValue,
                participants: shareParticipants,
                bundleId: bundleId
            )
        }

        return CreateExpenseEqualRequest(
            title: title,
            note: nil,
            plannedAmount: MoneyCodec.decimalString(fromMinorUnits: amount),
            splitType: splitType.rawValue,
            participants: participants,
            bundleId: bundleId
        )
    }

    private func buildPairExpenseRequest(
        pairId: Int,
        title: String,
        amount: Int,
        splitType: SplitType
    ) async throws -> Encodable {
        if splitType == .equal {
            return CreatePairExpenseRequest(
                title: title,
                amount: MoneyCodec.decimalString(fromMinorUnits: amount),
                note: nil,
                splitType: splitType.rawValue
            )
        }

        let pairResponse: PairEnvelope = try await APIClient.shared.request(.pair(id: pairId))
        let userIds = Array(Set((pairResponse.pair.users ?? []).map(\.id))).sorted()
        guard userIds.count == 2 else {
            throw NSError(
                domain: "ExpensesViewModel",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Could not resolve both pair users for custom split."]
            )
        }

        let shares = distributeAmount(amount, across: userIds)
        let participants = userIds.map {
            ExpenseShareParticipant(
                userId: $0,
                shareAmount: MoneyCodec.decimalString(fromMinorUnits: shares[$0] ?? 0)
            )
        }

        return CreatePairExpenseCustomRequest(
            title: title,
            amount: MoneyCodec.decimalString(fromMinorUnits: amount),
            note: nil,
            splitType: splitType.rawValue,
            participants: participants
        )
    }

    private func distributeAmount(_ amount: Int, across participants: [Int]) -> [Int: Int] {
        guard !participants.isEmpty else { return [:] }
        let base = amount / participants.count
        let remainder = amount % participants.count
        var result: [Int: Int] = [:]
        for (index, userId) in participants.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }
        return result
    }
}

private struct CreateExpenseEqualRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let splitType: Int
    let participants: [Int]
    let bundleId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, participants
        case plannedAmount = "planned_amount"
        case splitType = "split_type"
        case bundleId = "bundle_id"
    }
}

private struct ExpenseShareParticipant: Encodable {
    let userId: Int
    let shareAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case shareAmount = "share_amount"
    }
}

private struct CreateExpenseCustomRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let bundleId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, participants
        case plannedAmount = "planned_amount"
        case splitType = "split_type"
        case bundleId = "bundle_id"
    }
}

private struct CreatePairExpenseRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let splitType: Int

    enum CodingKeys: String, CodingKey {
        case title, amount, note
        case splitType = "split_type"
    }
}

private struct CreatePairExpenseCustomRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let splitType: Int
    let participants: [ExpenseShareParticipant]

    enum CodingKeys: String, CodingKey {
        case title, amount, note, participants
        case splitType = "split_type"
    }
}
