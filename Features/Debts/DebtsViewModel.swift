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

    let scope: ScopeContext

    init(scope: ScopeContext) {
        self.scope = scope
    }

    func fetchDebts() async {
        isLoading = true
        errorMessage = nil
        do {
            let response: DebtListResponse = try await APIClient.shared.request(listEndpoint())
            self.debts = response.data
            let debtIds = Set(response.data.map(\.id))
            draftAmountFallbackByDebtId = draftAmountFallbackByDebtId.filter { debtIds.contains($0.key) }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func fetchDebtDetails(debtId: Int) async {
        isLoading = true
        do {
            let response: APIResponse<Debt> = try await APIClient.shared.request(detailEndpoint(debtId: debtId))
            self.selectedDebt = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func createDebt(title: String, amount: String, borrowerId: Int, lenderIds: [Int]) async -> Bool {
        guard !title.isEmpty, !amount.isEmpty, !lenderIds.isEmpty else {
            errorMessage = "Title, Amount, and at least one lender are required"
            return false
        }

        guard case .group(let groupId) = scope else {
            errorMessage = "Group debt creation is only available in groups"
            return false
        }

        isLoading = true
        do {
            let sanitizedAmount = Int(amount.replacingOccurrences(of: " ", with: "")) ?? 0
            guard sanitizedAmount > 0 else {
                isLoading = false
                errorMessage = "Enter a valid amount"
                return false
            }
            let perPersonAmount = sanitizedAmount / max(lenderIds.count, 1)

            let participants = lenderIds.map { userId in
                Participation(userId: userId, plannedAmount: String(perPersonAmount))
            }

            let request = CreateDebtRequest(
                title: title,
                note: "Created from app",
                borrowerId: borrowerId,
                mode: 2,
                splitType: 2,
                participants: participants
            )
            let response: APIResponse<Debt> = try await APIClient.shared.request(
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

    func createPairDebt(title: String, amount: String, mode: DebtMode = .collectOnly) async -> Bool {
        guard !title.isEmpty, !amount.isEmpty else {
            errorMessage = "Title and Amount are required"
            return false
        }

        guard case .pair(let pairId) = scope else {
            errorMessage = "Pair debt creation is only available in pairs"
            return false
        }

        let sanitizedAmount = Int(amount.replacingOccurrences(of: " ", with: "")) ?? 0
        guard sanitizedAmount > 0 else {
            errorMessage = "Enter a valid amount"
            return false
        }

        isLoading = true

        do {
            let request = CreatePairDebtRequest(title: title, amount: sanitizedAmount, note: nil, mode: mode.rawValue)
            let response: APIResponse<Debt> = try await APIClient.shared.request(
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
            try await APIClient.shared.requestVoid(finalizeEndpoint(debtId: debtId), method: "POST")
            await fetchDebtDetails(debtId: debtId)
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func payDebt(debtId: Int, amount: String) async -> Bool {
        let sanitizedAmount = Int(amount.replacingOccurrences(of: " ", with: "")) ?? 0
        guard sanitizedAmount > 0 else {
            errorMessage = "Enter a valid amount"
            return false
        }

        isLoading = true
        do {
            let request = PayExecuteRequest(
                amount: sanitizedAmount,
                mode: .target,
                target: PayTarget(sourceType: .debt, sourceId: debtId),
                idempotencyKey: nil
            )

            let response: APIResponse<PayExecutionResult> = try await APIClient.shared.request(payExecuteEndpoint(), method: "POST", body: request)
            lastPaymentResult = response.data
            await fetchDebtDetails(debtId: debtId)
            isLoading = false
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
            return .listDebts(groupId: groupId)
        case .pair(let pairId):
            return .listPairDebts(pairId: pairId)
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

    private func payExecuteEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .groupPayExecute(groupId: groupId)
        case .pair(let pairId):
            return .pairPayExecute(pairId: pairId)
        }
    }
}

struct CreateDebtRequest: Codable {
    let title: String
    let note: String
    let borrowerId: Int
    let mode: Int
    let splitType: Int
    let participants: [Participation]

    enum CodingKeys: String, CodingKey {
        case title, note, participants, mode
        case borrowerId = "borrower_id"
        case splitType = "split_type"
    }
}

struct Participation: Codable {
    let userId: Int
    let plannedAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
    }
}

private struct CreatePairDebtRequest: Codable {
    let title: String
    let amount: Int
    let note: String?
    let mode: Int
}
