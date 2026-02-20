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
    @Published private(set) var participantOverridesByExpenseId: [Int: [Int]] = [:]

    let scope: ScopeContext
    private let iso8601Formatter = ISO8601DateFormatter()
    private let pageSize = 40
    private let maxPages = 20

    init(scope: ScopeContext) {
        self.scope = scope
    }

    func fetchExpenses() async {
        isLoading = true
        errorMessage = nil

        do {
            self.expenses = try await fetchAllExpenses()
            pruneParticipantOverrides()
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private func fetchAllExpenses() async throws -> [Expense] {
        var merged: [Expense] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: ExpenseListResponse = try await APIClient.shared.request(
                listEndpoint(page: page, perPage: pageSize)
            )
            let appendedCount = appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func appendUnique(
        _ incoming: [Expense],
        to target: inout [Expense],
        seenIDs: inout Set<Int>
    ) -> Int {
        var appended = 0
        for expense in incoming where seenIDs.insert(expense.id).inserted {
            target.append(expense)
            appended += 1
        }
        return appended
    }

    private func resolveHasMore(
        pagination: APIPagination?,
        fetchedCount: Int,
        appendedCount: Int,
        page: Int
    ) -> Bool {
        if let pagination {
            return pagination.hasMorePages
        }
        if page > 1, appendedCount == 0 {
            return false
        }
        return fetchedCount >= pageSize && fetchedCount > 0
    }

    func fetchExpenseDetails(expenseId: Int) async {
        isLoading = true

        do {
            let response: ExpensePayloadResponse = try await APIClient.shared.request(detailEndpoint(expenseId: expenseId))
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
            let response: ExpensePayloadResponse = try await APIClient.shared.request(
                finalizeEndpoint(expenseId: expenseId),
                method: "POST"
            )
            let finalizedParticipantIds = Array(
                Set(response.data.participants?.map(\.userId) ?? [])
            ).sorted()
            if !finalizedParticipantIds.isEmpty {
                participantOverridesByExpenseId[expenseId] = finalizedParticipantIds
            }
            await fetchExpenseDetails(expenseId: expenseId)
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
            await fetchExpenses()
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
            errorMessage = "enter_valid_amount".localized
            return false
        }

        isLoading = true

        do {
            let request = PayExecuteRequest(
                amount: sanitizedAmount,
                mode: .target,
                target: PayTarget(sourceType: .expense, sourceId: expenseId),
                payCurrencyCode: preferredPayCurrencyCode(),
                sourceCurrencyCode: nil,
                idempotencyKey: UUID().uuidString
            )

            let response: APIResponse<PayExecutionResult> = try await APIClient.shared.request(payExecuteEndpoint(), method: "POST", body: request)
            lastPaymentResult = response.data
            await fetchExpenseDetails(expenseId: expenseId)
            await fetchExpensePayments(expenseId: expenseId)
            await fetchExpenses()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func createExpense(
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String] = [:],
        bundleId: Int? = nil,
        currencyCode: String = "UZS"
    ) async -> Bool {
        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: amount) ?? 0
        guard !title.isEmpty, !amount.isEmpty else {
            errorMessage = "title_amount_required".localized
            return false
        }
        guard sanitizedAmount > 0 else {
            errorMessage = "enter_valid_amount".localized
            return false
        }

        let uniqueParticipants = Array(Set(participants)).sorted()

        if case .group = scope, uniqueParticipants.isEmpty {
            errorMessage = "select_participant".localized
            return false
        }

        var customSharesMinorByUserId: [Int: Int] = [:]
        if splitType == .custom {
            guard !customSharesByUserId.isEmpty else {
                errorMessage = "enter_custom_shares".localized
                return false
            }
            for participantId in uniqueParticipants {
                guard let raw = customSharesByUserId[participantId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    errorMessage = "custom_share_invalid".localized
                    return false
                }
                customSharesMinorByUserId[participantId] = parsed
            }

            let customTotal = customSharesMinorByUserId.values.reduce(0, +)
            guard customTotal == sanitizedAmount else {
                errorMessage = "error_custom_shares_total".localized
                return false
            }
        }

        let normalizedCurrencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"

        isLoading = true
        errorMessage = nil

        do {
            var createdExpenseId: Int?
            switch scope {
            case .group(let groupId):
                let request = buildGroupExpenseRequest(
                    title: title,
                    amount: sanitizedAmount,
                    splitType: splitType,
                    participants: uniqueParticipants,
                    customSharesMinorByUserId: customSharesMinorByUserId,
                    bundleId: bundleId,
                    currencyCode: normalizedCurrencyCode
                )
                let response: ExpensePayloadResponse = try await APIClient.shared.request(
                    .createExpense(groupId: groupId),
                    method: "POST",
                    body: request
                )
                createdExpenseId = response.data.id
            case .pair(let pairId):
                let request = try await buildPairExpenseRequest(
                    pairId: pairId,
                    title: title,
                    amount: sanitizedAmount,
                    splitType: splitType,
                    participants: uniqueParticipants,
                    customSharesMinorByUserId: customSharesMinorByUserId,
                    currencyCode: normalizedCurrencyCode
                )
                try await APIClient.shared.requestVoid(.createPairExpense(pairId: pairId), method: "POST", body: request)
            }

            if case .group = scope,
               let createdExpenseId {
                participantOverridesByExpenseId[createdExpenseId] = uniqueParticipants
            }

            await fetchExpenses()
            if case .group = scope,
               createdExpenseId == nil {
                registerParticipantOverrideIfNeeded(
                    requestedParticipants: uniqueParticipants,
                    title: title,
                    plannedAmount: sanitizedAmount,
                    splitType: splitType,
                    currencyCode: normalizedCurrencyCode
                )
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func listEndpoint(page: Int? = nil, perPage: Int? = nil) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .listExpenses(groupId: groupId, page: page, perPage: perPage)
        case .pair(let pairId):
            return .listPairExpenses(pairId: pairId, page: page, perPage: perPage)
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

    private func buildGroupExpenseRequest(
        title: String,
        amount: Int,
        splitType: SplitType,
        participants: [Int],
        customSharesMinorByUserId: [Int: Int],
        bundleId: Int?,
        currencyCode: String
    ) -> Encodable {
        if splitType == .custom {
            let shareParticipants: [ExpenseShareParticipant] = participants.sorted().compactMap { participantId in
                guard let shareMinor = customSharesMinorByUserId[participantId] else { return nil }
                return ExpenseShareParticipant(
                    userId: participantId,
                    shareAmount: MoneyCodec.decimalString(fromMinorUnits: shareMinor)
                )
            }
            return CreateExpenseCustomRequest(
                title: title,
                note: nil,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: amount),
                currencyCode: currencyCode,
                splitType: splitType.rawValue,
                participants: shareParticipants,
                participantIds: participants,
                bundleId: bundleId
            )
        }

        return CreateExpenseEqualRequest(
            title: title,
            note: nil,
            plannedAmount: MoneyCodec.decimalString(fromMinorUnits: amount),
            currencyCode: currencyCode,
            splitType: splitType.rawValue,
            participants: participants,
            participantIds: participants,
            bundleId: bundleId
        )
    }

    private func registerParticipantOverrideIfNeeded(
        requestedParticipants: [Int],
        title: String,
        plannedAmount: Int,
        splitType: SplitType,
        currencyCode: String
    ) {
        guard case .group = scope else { return }

        let normalizedRequested = Array(Set(requestedParticipants)).sorted()
        guard !normalizedRequested.isEmpty else { return }

        let normalizedTitle = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let normalizedCurrency = MoneyCodec.normalizedCurrencyCode(currencyCode)

        let candidate = expenses
            .filter { expense in
                guard expense.splitType == splitType else { return false }
                guard expense.plannedAmount == plannedAmount else { return false }
                guard expense.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle else {
                    return false
                }
                if let normalizedCurrency {
                    return MoneyCodec.normalizedCurrencyCode(expense.currencyCode) == normalizedCurrency
                }
                return true
            }
            .sorted { lhs, rhs in
                let lhsDate = isoDate(from: lhs.createdAt)
                let rhsDate = isoDate(from: rhs.createdAt)
                if let lhsDate, let rhsDate, lhsDate != rhsDate {
                    return lhsDate > rhsDate
                }
                return lhs.id > rhs.id
            }
            .first

        guard let candidate else { return }

        let decodedIds = Set(candidate.participants?.map(\.userId) ?? [])
        let requestedSet = Set(normalizedRequested)
        if decodedIds.isSuperset(of: requestedSet) {
            participantOverridesByExpenseId.removeValue(forKey: candidate.id)
            return
        }

        participantOverridesByExpenseId[candidate.id] = normalizedRequested
    }

    private func pruneParticipantOverrides() {
        guard !participantOverridesByExpenseId.isEmpty else { return }

        let decodedParticipantsByExpenseId = Dictionary(uniqueKeysWithValues: expenses.map { expense in
            (expense.id, Set(expense.participants?.map(\.userId) ?? []))
        })

        participantOverridesByExpenseId = participantOverridesByExpenseId.filter { expenseId, overrideIds in
            guard let decodedIds = decodedParticipantsByExpenseId[expenseId] else { return false }
            return decodedIds.isEmpty || !decodedIds.isSuperset(of: Set(overrideIds))
        }
    }

    private func isoDate(from value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        return iso8601Formatter.date(from: value)
    }

    func fetchPairParticipants() async -> [PairUser] {
        guard case .pair(let pairId) = scope else { return [] }
        do {
            let pairResponse: PairEnvelope = try await APIClient.shared.request(.pair(id: pairId))
            return pairResponse.pair.users ?? []
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    private func buildPairExpenseRequest(
        pairId: Int,
        title: String,
        amount: Int,
        splitType: SplitType,
        participants: [Int],
        customSharesMinorByUserId: [Int: Int],
        currencyCode: String
    ) async throws -> Encodable {
        if splitType == .equal {
            return CreatePairExpenseRequest(
                title: title,
                amount: MoneyCodec.decimalString(fromMinorUnits: amount),
                note: nil,
                currencyCode: currencyCode,
                splitType: splitType.rawValue
            )
        }

        let pairResponse: PairEnvelope = try await APIClient.shared.request(.pair(id: pairId))
        let userIds = Array(Set((pairResponse.pair.users ?? []).map(\.id))).sorted()
        let pairUsers = (pairResponse.pair.users ?? []).reduce((PairUser?, PairUser?)(nil, nil)) { (acc, user) in
            if acc.0 == nil { return (user, acc.1) }
            if acc.1 == nil { return (acc.0, user) }
            return acc
        }
        guard let u1 = pairUsers.0, let u2 = pairUsers.1 else {
            throw NSError(
                domain: "ExpensesViewModel",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "pair_split_both".localized]
            )
        }
        
        let shares: [Int: Int]
        if customSharesMinorByUserId.isEmpty {
            shares = distributeAmount(amount, across: userIds)
        } else {
            guard customSharesMinorByUserId.keys.contains(u1.id) && customSharesMinorByUserId.keys.contains(u2.id) else {
                throw NSError(
                    domain: "ExpensesViewModel",
                    code: 400,
                    userInfo: [NSLocalizedDescriptionKey: "pair_split_inclusive".localized]
                )
            }
            
            var parsed: [Int: Int] = [:]
            var totalCustom = 0
            for (uid, val) in customSharesMinorByUserId {
                guard val > 0 else {
                    throw NSError(
                        domain: "ExpensesViewModel",
                        code: 400,
                        userInfo: [NSLocalizedDescriptionKey: "custom_share_invalid".localized]
                    )
                }
                parsed[uid] = val
                totalCustom += val
            }
            if totalCustom != amount {
                throw NSError(
                    domain: "ExpensesViewModel",
                    code: 400,
                    userInfo: [NSLocalizedDescriptionKey: "custom_share_sum_mismatch".localized]
                )
            }
            shares = parsed
        }

        let shareParticipants = userIds.map {
            ExpenseShareParticipant(
                userId: $0,
                shareAmount: MoneyCodec.decimalString(fromMinorUnits: shares[$0] ?? 0)
            )
        }

        return CreatePairExpenseCustomRequest(
                title: title,
                amount: MoneyCodec.decimalString(fromMinorUnits: amount),
                note: nil,
                currencyCode: currencyCode,
                splitType: splitType.rawValue,
                participants: shareParticipants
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

    private func preferredPayCurrencyCode() -> String? {
        let raw = UserDefaults.standard.string(forKey: "preferred_pay_currency_code")
        guard let normalized = MoneyCodec.normalizedCurrencyCode(raw),
              normalized != "DEFAULT" else {
            return nil
        }
        return normalized
    }
}

private struct ExpensePayloadResponse: Decodable {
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

private struct CreateExpenseEqualRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let currencyCode: String
    let splitType: Int
    let participants: [Int]
    let participantIds: [Int]?
    let bundleId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, participants
        case participantIds = "participant_ids"
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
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
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let participantIds: [Int]?
    let bundleId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, participants
        case participantIds = "participant_ids"
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case bundleId = "bundle_id"
    }
}

private struct CreatePairExpenseRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int

    enum CodingKeys: String, CodingKey {
        case title, amount, note
        case currencyCode = "currency_code"
        case splitType = "split_type"
    }
}

private struct CreatePairExpenseCustomRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]

    enum CodingKeys: String, CodingKey {
        case title, amount, note, participants
        case currencyCode = "currency_code"
        case splitType = "split_type"
    }
}
