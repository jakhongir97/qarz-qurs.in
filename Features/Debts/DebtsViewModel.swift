import Foundation
import Swift

@MainActor
class DebtsViewModel: ObservableObject {
    @Published var debts: [Debt] = []
    @Published var selectedDebt: Debt?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private var draftAmountFallbackByDebtId: [Int: Int] = [:]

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
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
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
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }

    func createDebt(
        title: String,
        amount: String,
        creditorId: Int,
        lenderIds: [Int],
        mode: DebtMode = .repayExact,
        splitType: SplitType = .custom,
        customAmountsByLenderId: [Int: String] = [:],
        note: String? = nil,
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
            creditorId: creditorId,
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
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func createPairDebt(
        title: String,
        amount: String,
        // Independent defaults: the direction matches the server's own default
        // for an omitted field, the mode is only the settlement rule.
        direction: DebtDirection = .theyOweMe,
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
            direction: direction,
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
            debts.removeAll { $0.id == response.data.id }
            debts.insert(response.data, at: 0)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func fallbackAmount(for debtId: Int) -> Int? {
        draftAmountFallbackByDebtId[debtId]
    }

    func finalizeDebt(debtId: Int, refreshAfterSuccess: Bool = true) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        do {
            try await apiClient.requestVoid(finalizeEndpoint(debtId: debtId), method: "POST")
            if refreshAfterSuccess {
                await fetchDebtDetails(debtId: debtId)
                await fetchDebts()
            }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func decideDebtParticipant(debtId: Int, request: ParticipantDecisionRequest) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<DebtParticipantDecisionResult> = try await apiClient.request(
                participantDecisionEndpoint(debtId: debtId),
                method: "POST",
                body: request
            )
            guard response.data.debtId == debtId else {
                throw APIError.decodingError
            }

            let detailResponse: APIResponse<Debt> = try await apiClient.request(
                detailEndpoint(debtId: debtId)
            )
            let refreshedDebts = try await fetchAllDebts()
            selectedDebt = detailResponse.data
            debts = refreshedDebts
            let debtIds = Set(refreshedDebts.map(\.id))
            draftAmountFallbackByDebtId = draftAmountFallbackByDebtId.filter { debtIds.contains($0.key) }
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    func deleteDraftDebt(debtId: Int) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        do {
            try await apiClient.requestVoid(cancelEndpoint(debtId: debtId), method: "DELETE")
            debts.removeAll { $0.id == debtId }
            selectedDebt = nil
            isLoading = false
            Analytics.track(
                "debt_draft_deleted",
                properties: ["scope_type": scopePayType().rawValue]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track(
                "debt_draft_delete_failed",
                properties: ["scope_type": scopePayType().rawValue]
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

}
