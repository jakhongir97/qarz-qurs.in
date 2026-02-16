import Foundation
import Combine

@MainActor
class PairDetailViewModel: ObservableObject {
    @Published var pair: Pair?
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var dueSummary: PairDueSummary?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let pairId: Int
    private var realtimeScopeUpdatedCancellable: AnyCancellable?

    init(pairId: Int) {
        self.pairId = pairId
        observeRealtimeScopeUpdates()
    }

    func fetchPairDetails() async {
        isLoading = true
        errorMessage = nil

        do {
            async let pairResponse: PairEnvelope = APIClient.shared.request(.pair(id: pairId))
            async let expensesResponse: ExpenseListResponse = APIClient.shared.request(.listPairExpenses(pairId: pairId))
            async let debtsResponse: DebtListResponse = APIClient.shared.request(.listPairDebts(pairId: pairId))
            async let dueResponse: APIResponse<PairDueSummary> = APIClient.shared.request(.pairDue(pairId: pairId))

            let (pairEnvelope, expensesList, debtsList, dueEnvelope) = try await (pairResponse, expensesResponse, debtsResponse, dueResponse)

            pair = pairEnvelope.pair
            expenses = expensesList.data
            debts = debtsList.data
            dueSummary = dueEnvelope.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private func observeRealtimeScopeUpdates() {
        let pairId = self.pairId

        realtimeScopeUpdatedCancellable = NotificationCenter.default
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { event in
                event.scopeType == .pair && event.scopeId == pairId
            }
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.fetchPairDetails()
                }
            }
    }
}
