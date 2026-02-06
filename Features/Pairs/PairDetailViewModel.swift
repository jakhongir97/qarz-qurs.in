import Foundation

@MainActor
class PairDetailViewModel: ObservableObject {
    @Published var pair: Pair?
    @Published var expenses: [Expense] = []
    @Published var debts: [Debt] = []
    @Published var dueSummary: PairDueSummary?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    let pairId: Int

    init(pairId: Int) {
        self.pairId = pairId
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
}
