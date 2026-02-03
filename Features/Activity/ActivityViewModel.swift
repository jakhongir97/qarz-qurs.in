
import Foundation

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var obligations: [Obligation] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    struct ActivitySection: Identifiable {
        let id: String
        let title: String
        let date: Date
        let items: [Obligation]
    }

    var sections: [ActivitySection] {
        let calendar = Calendar.current
        let formatter = ISO8601DateFormatter()

        let grouped = Dictionary(grouping: obligations) { obligation -> Date in
            if let date = formatter.date(from: obligation.createdAt) {
                return calendar.startOfDay(for: date)
            }
            return Date.distantPast
        }

        return grouped.map { date, items in
            let title = sectionTitle(for: date)
            let sortedItems = items.sorted { lhs, rhs in
                let leftDate = formatter.date(from: lhs.createdAt) ?? .distantPast
                let rightDate = formatter.date(from: rhs.createdAt) ?? .distantPast
                return leftDate > rightDate
            }
            return ActivitySection(
                id: "\(date.timeIntervalSince1970)",
                title: title,
                date: date,
                items: sortedItems
            )
        }
        .sorted { $0.date > $1.date }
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
    
    private func sectionTitle(for date: Date) -> String {
        if date == Date.distantPast { return "Unknown" }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}
