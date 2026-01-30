
import Foundation

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var obligations: [Obligation] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    var groupedObligations: [String: [Obligation]] {
        Dictionary(grouping: obligations) { obligation in
            formatDate(obligation.createdAt)
        }
    }
    
    func fetchObligations() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let response: ObligationListResponse = try await APIClient.shared.request(.obligations)
            self.obligations = response.data
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            print("Failed to fetch obligations: \(error)")
        }
    }
    
    private func formatDate(_ isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else {
            return "Unknown"
        }
        
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "MMM d"
            return dateFormatter.string(from: date)
        }
    }
}
