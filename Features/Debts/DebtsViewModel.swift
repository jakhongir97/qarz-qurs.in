import Foundation
import Swift

@MainActor
class DebtsViewModel: ObservableObject {
    @Published var debts: [Debt] = []
    @Published var selectedDebt: Debt?
    @Published var lastPaymentResult: PayExecutionResult?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private var draftAmountFallbackByDebtId: [Int: Int] = [:]
    private var pendingPayIdempotencyKeyByDebtId: [Int: [Int: String]] = [:]

    let scope: ScopeContext
    private let apiClient: APIClient
    private let pageSize = 40
    private let maxPages = 20

    init(scope: ScopeContext, apiClient: APIClient = .shared) {
        self.scope = scope
        self.apiClient = apiClient
    }

    func fetchDebts() async {
        isLoading = true
        errorMessage = nil
        do {
            let fetchedDebts = try await fetchAllDebts()
            self.debts = fetchedDebts
            let debtIds = Set(fetchedDebts.map(\.id))
            draftAmountFallbackByDebtId = draftAmountFallbackByDebtId.filter { debtIds.contains($0.key) }
            pendingPayIdempotencyKeyByDebtId = pendingPayIdempotencyKeyByDebtId.filter { debtIds.contains($0.key) }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private func fetchAllDebts() async throws -> [Debt] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: DebtListResponse = try await apiClient.request(
                listEndpoint(page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    func fetchDebtDetails(debtId: Int) async {
        isLoading = true
        do {
            let response: APIResponse<Debt> = try await apiClient.request(detailEndpoint(debtId: debtId))
            self.selectedDebt = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func createDebt(
        title: String,
        amount: String,
        borrowerId: Int,
        lenderIds: [Int],
        mode: DebtMode = .repayExact,
        splitType: SplitType = .custom,
        customAmountsByLenderId: [Int: String] = [:],
        note: String? = "Created from app",
        currencyCode: String = "UZS"
    ) async -> Bool {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty, !lenderIds.isEmpty else {
            errorMessage = "title_amount_lender_required".localized
            return false
        }

        guard case .group(let groupId) = scope else {
            errorMessage = "group_debt_only_in_groups".localized
            return false
        }

        isLoading = true
        do {
            let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
            guard sanitizedAmount > 0 else {
                isLoading = false
                errorMessage = "enter_valid_amount".localized
                return false
            }
            let uniqueLenderIds = Array(Set(lenderIds.filter { $0 != borrowerId })).sorted()
            guard !uniqueLenderIds.isEmpty else {
                isLoading = false
                errorMessage = "borrower_cannot_be_participant".localized
                return false
            }
            if splitType == .equal && sanitizedAmount < uniqueLenderIds.count {
                isLoading = false
                errorMessage = "amount_too_small_equal".localized
                return false
            }
            if splitType == .equal && sanitizedAmount % uniqueLenderIds.count != 0 {
                isLoading = false
                errorMessage = "equal_split_divide_evenly".localized
                return false
            }
            if splitType == .custom {
                guard !customAmountsByLenderId.isEmpty else {
                    isLoading = false
                    errorMessage = "enter_custom_amounts".localized
                    return false
                }

                var customSum = 0
                for lenderId in uniqueLenderIds {
                    guard let raw = customAmountsByLenderId[lenderId],
                          let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                          parsed > 0 else {
                        isLoading = false
                        errorMessage = "custom_amount_invalid".localized
                        return false
                    }
                    customSum += parsed
                }

                guard customSum == sanitizedAmount else {
                    isLoading = false
                    errorMessage = "custom_amounts_total_mismatch".localized
                    return false
                }
            }

            let normalizedCurrencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"

            let trimmedNote: String? = {
                guard let note else { return nil }
                let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
                return cleaned.isEmpty ? nil : cleaned
            }()

            let request = buildGroupDebtRequest(
                title: normalizedTitle,
                note: trimmedNote,
                borrowerId: borrowerId,
                mode: mode,
                splitType: splitType,
                targetAmount: sanitizedAmount,
                lenderIds: uniqueLenderIds,
                customAmountsByLenderId: customAmountsByLenderId,
                currencyCode: normalizedCurrencyCode
            )

            let response: APIResponse<Debt> = try await apiClient.request(
                .createDebt(groupId: groupId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = sanitizedAmount

            isLoading = false
            await fetchDebts()
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func createPairDebt(
        title: String,
        amount: String,
        mode: DebtMode = .repayExact,
        note: String? = nil,
        currencyCode: String = "UZS"
    ) async -> Bool {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty else {
            errorMessage = "title_amount_required".localized
            return false
        }

        guard case .pair(let pairId) = scope else {
            errorMessage = "pair_debt_only_in_pairs".localized
            return false
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            errorMessage = "enter_valid_amount".localized
            return false
        }

        isLoading = true

        do {
            let normalizedCurrencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
            let trimmedNote: String? = {
                guard let note else { return nil }
                let cleaned = note.trimmingCharacters(in: .whitespacesAndNewlines)
                return cleaned.isEmpty ? nil : cleaned
            }()
            let request = CreatePairDebtRequest(
                title: normalizedTitle,
                amount: MoneyCodec.decimalString(fromMinorUnits: sanitizedAmount),
                note: trimmedNote,
                currencyCode: normalizedCurrencyCode,
                mode: mode.rawValue
            )
            let response: APIResponse<Debt> = try await apiClient.request(
                .createPairDebt(pairId: pairId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = sanitizedAmount
            isLoading = false
            await fetchDebts()
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func fallbackAmount(for debtId: Int) -> Int? {
        draftAmountFallbackByDebtId[debtId]
    }

    func finalizeDebt(debtId: Int) async -> Bool {
        isLoading = true
        do {
            try await apiClient.requestVoid(finalizeEndpoint(debtId: debtId), method: "POST")
            await fetchDebtDetails(debtId: debtId)
            await fetchDebts()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func payDebt(debtId: Int, amount: String) async -> Bool {
        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: amount) ?? 0
        guard sanitizedAmount > 0 else {
            errorMessage = "enter_valid_amount".localized
            return false
        }

        isLoading = true
        do {
            let idempotencyKey = resolveIdempotencyKeyForDebtPayment(debtId: debtId, amount: sanitizedAmount)
            let request = UnifiedPayExecuteRequest(
                scopeType: scopePayType(),
                scopeId: scope.id,
                amount: sanitizedAmount,
                mode: .target,
                target: PayTarget(sourceType: .debt, sourceId: debtId),
                payCurrencyCode: preferredPayCurrencyCode(),
                sourceCurrencyCode: nil,
                settlementStrategy: .simplified,
                paymentChannel: .direct,
                idempotencyKey: idempotencyKey
            )

            let response: APIResponse<PayExecutionResult> = try await apiClient.request(
                .unifiedPayExecute,
                method: "POST",
                body: request
            )
            lastPaymentResult = response.data
            clearIdempotencyKeyForDebtPayment(debtId: debtId, amount: sanitizedAmount)
            await fetchDebtDetails(debtId: debtId)
            await fetchDebts()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func cancelDebt(
        debtId: Int,
        reasonCode: String,
        reasonNote: String?
    ) async -> Bool {
        let normalizedReason = reasonCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedReason.isEmpty else {
            errorMessage = "Cancellation reason is required."
            return false
        }

        let trimmedNote: String? = {
            guard let reasonNote else { return nil }
            let cleaned = reasonNote.trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned.isEmpty ? nil : cleaned
        }()
        let reasonNotePresent = trimmedNote != nil

        isLoading = true
        do {
            let request = DebtCancellationRequest(
                reasonCode: normalizedReason,
                reasonNote: trimmedNote
            )
            try await apiClient.requestVoid(cancelEndpoint(debtId: debtId), method: "DELETE", body: request)
            await fetchDebtDetails(debtId: debtId)
            await fetchDebts()
            isLoading = false
            Analytics.track(
                "debt_cancelled",
                properties: [
                    "scope_type": scopePayType().rawValue,
                    "debt_cancel_reason_present": "true",
                    "reason_note_present": reasonNotePresent ? "true" : "false"
                ]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track(
                "debt_cancel_failed",
                properties: [
                    "scope_type": scopePayType().rawValue,
                    "debt_cancel_reason_present": "true",
                    "reason_note_present": reasonNotePresent ? "true" : "false"
                ]
            )
            return false
        }
    }

    private func listEndpoint(page: Int? = nil, perPage: Int? = nil) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .listDebts(groupId: groupId, page: page, perPage: perPage)
        case .pair(let pairId):
            return .listPairDebts(pairId: pairId, page: page, perPage: perPage)
        }
    }

    private func detailEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .debtDetails(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .pairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func finalizeEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .finalizeDebt(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .finalizePairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func cancelEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .cancelDebt(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .cancelPairDebt(pairId: pairId, debtId: debtId)
        }
    }

    private func scopePayType() -> PayScopeType {
        switch scope {
        case .group:
            return .group
        case .pair:
            return .pair
        }
    }

    private func buildGroupDebtRequest(
        title: String,
        note: String?,
        borrowerId: Int,
        mode: DebtMode,
        splitType: SplitType,
        targetAmount: Int,
        lenderIds: [Int],
        customAmountsByLenderId: [Int: String],
        currencyCode: String
    ) -> Encodable {
        if splitType == .equal {
            let count = lenderIds.count
            let perMemberAmount = targetAmount / count
            return CreateDebtEqualRequest(
                title: title,
                note: note,
                borrowerId: borrowerId,
                mode: mode.rawValue,
                splitType: splitType.rawValue,
                perMemberAmount: MoneyCodec.decimalString(fromMinorUnits: perMemberAmount),
                currencyCode: currencyCode,
                participants: lenderIds
            )
        }

        let defaultSplit = distributeAmount(targetAmount, across: lenderIds)
        let participants = lenderIds.map { userId in
            let customMinorAmount = customAmountsByLenderId[userId]
                .flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
            let plannedAmount = max(customMinorAmount ?? defaultSplit[userId] ?? 0, 1)
            return DebtPlannedParticipant(
                userId: userId,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: plannedAmount)
            )
        }

        return CreateDebtCustomRequest(
            title: title,
            note: note,
            borrowerId: borrowerId,
            mode: mode.rawValue,
            splitType: splitType.rawValue,
            currencyCode: currencyCode,
            participants: participants
        )
    }

    private func distributeAmount(_ amount: Int, across participantIds: [Int]) -> [Int: Int] {
        guard !participantIds.isEmpty else { return [:] }
        let base = amount / participantIds.count
        let remainder = amount % participantIds.count
        var result: [Int: Int] = [:]
        for (index, userId) in participantIds.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }
        return result
    }

    private func preferredPayCurrencyCode() -> String? {
        CurrencyPreferences.preferredPayCurrencyCodeFromDefaults()
    }

    private func resolveIdempotencyKeyForDebtPayment(debtId: Int, amount: Int) -> String {
        var keysByAmount = pendingPayIdempotencyKeyByDebtId[debtId] ?? [:]
        if let cached = keysByAmount[amount] {
            return cached
        }
        let generated = UUID().uuidString
        keysByAmount[amount] = generated
        pendingPayIdempotencyKeyByDebtId[debtId] = keysByAmount
        return generated
    }

    private func clearIdempotencyKeyForDebtPayment(debtId: Int, amount: Int) {
        guard var keysByAmount = pendingPayIdempotencyKeyByDebtId[debtId] else { return }
        keysByAmount[amount] = nil
        if keysByAmount.isEmpty {
            pendingPayIdempotencyKeyByDebtId[debtId] = nil
        } else {
            pendingPayIdempotencyKeyByDebtId[debtId] = keysByAmount
        }
    }
}

private struct CreateDebtEqualRequest: Encodable {
    let title: String
    let note: String?
    let borrowerId: Int
    let mode: Int
    let splitType: Int
    let perMemberAmount: String
    let currencyCode: String
    let participants: [Int]

    enum CodingKeys: String, CodingKey {
        case title, note, mode, participants
        case borrowerId = "borrower_id"
        case splitType = "split_type"
        case perMemberAmount = "per_member_amount"
        case currencyCode = "currency_code"
    }
}

private struct DebtPlannedParticipant: Encodable {
    let userId: Int
    let plannedAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
    }
}

private struct CreateDebtCustomRequest: Encodable {
    let title: String
    let note: String?
    let borrowerId: Int
    let mode: Int
    let splitType: Int
    let currencyCode: String
    let participants: [DebtPlannedParticipant]

    enum CodingKeys: String, CodingKey {
        case title, note, mode, participants
        case borrowerId = "borrower_id"
        case splitType = "split_type"
        case currencyCode = "currency_code"
    }
}

private struct CreatePairDebtRequest: Codable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let mode: Int

    enum CodingKeys: String, CodingKey {
        case title, amount, note, mode
        case currencyCode = "currency_code"
    }
}

struct DebtCancellationRequest: Encodable {
    let reasonCode: String
    let reasonNote: String?

    enum CodingKeys: String, CodingKey {
        case reasonCode = "reason_code"
        case reasonNote = "reason_note"
    }
}
