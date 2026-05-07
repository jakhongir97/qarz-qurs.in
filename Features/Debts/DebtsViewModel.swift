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
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil
    ) async -> Bool {
        guard case .group(let groupId) = scope else {
            errorMessage = "group_debt_only_in_groups".localized
            return false
        }

        let input: DebtGroupCreateInput
        switch DebtCreationSupport.validateGroupInput(
            title: title,
            amount: amount,
            borrowerId: borrowerId,
            lenderIds: lenderIds,
            mode: mode,
            splitType: splitType,
            customAmountsByLenderId: customAmountsByLenderId,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            return false
        }

        isLoading = true
        do {
            let request = DebtCreationSupport.buildGroupRequest(from: input, note: note)

            let response: APIResponse<Debt> = try await apiClient.request(
                .createDebt(groupId: groupId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor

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
        currencyCode: String = "UZS",
        period: String? = nil,
        dueDate: String? = nil
    ) async -> Bool {
        guard case .pair(let pairId) = scope else {
            errorMessage = "pair_debt_only_in_pairs".localized
            return false
        }

        let input: DebtPairCreateInput
        switch DebtCreationSupport.validatePairInput(
            title: title,
            amount: amount,
            mode: mode,
            currencyCode: currencyCode,
            period: period,
            dueDate: dueDate
        ) {
        case .success(let resolvedInput):
            input = resolvedInput
        case .failure(let error):
            errorMessage = error.message
            return false
        }

        isLoading = true

        do {
            let request = DebtCreationSupport.buildPairRequest(from: input, note: note)
            let response: APIResponse<Debt> = try await apiClient.request(
                .createPairDebt(pairId: pairId),
                method: "POST",
                body: request
            )
            draftAmountFallbackByDebtId[response.data.id] = input.amountMinor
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

    func decideDebtParticipant(debtId: Int, request: ParticipantDecisionRequest) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<Debt> = try await apiClient.request(
                participantDecisionEndpoint(debtId: debtId),
                method: "POST",
                body: request
            )
            selectedDebt = response.data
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

    private func participantDecisionEndpoint(debtId: Int) -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .debtParticipantDecision(groupId: groupId, debtId: debtId)
        case .pair(let pairId):
            return .pairDebtParticipantDecision(pairId: pairId, debtId: debtId)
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
