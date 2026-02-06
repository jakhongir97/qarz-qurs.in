import Foundation

@MainActor
class PairsViewModel: ObservableObject {
    @Published var pairs: [Pair] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func fetchPairs() async {
        isLoading = true
        errorMessage = nil
        do {
            let response: PairListResponse = try await APIClient.shared.request(.pairs)
            pairs = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func createPair(with userId: Int) async -> Pair? {
        isLoading = true
        errorMessage = nil
        do {
            let response: PairEnvelope = try await APIClient.shared.request(.pairWith(userId: userId), method: "POST")
            isLoading = false
            return response.pair
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
