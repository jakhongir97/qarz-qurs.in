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

        let grouped = Dictionary(grouping: obligations) { obligation -> Date in
            if let date = DateParser.parse(obligation.createdAt) {
                return calendar.startOfDay(for: date)
            }
            return Date.distantPast
        }

        return grouped.map { date, items in
            let title = sectionTitle(for: date)
            let sortedItems = items.sorted { lhs, rhs in
                let leftDate = DateParser.parse(lhs.createdAt) ?? .distantPast
                let rightDate = DateParser.parse(rhs.createdAt) ?? .distantPast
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

        async let payBalancesResult = fetchBalancesResult(type: .pay)
        async let receiveBalancesResult = fetchBalancesResult(type: .receive)

        let payBalances = await payBalancesResult
        let receiveBalances = await receiveBalancesResult
        var collectedErrors: [String] = []

        let payItems: [MeBalanceItem]
        switch payBalances {
        case .success(let data):
            payItems = data.items
        case .failure(let error):
            payItems = []
            collectedErrors.append(readableMessage(for: error))
        }

        let receiveItems: [MeBalanceItem]
        switch receiveBalances {
        case .success(let data):
            receiveItems = data.items
        case .failure(let error):
            receiveItems = []
            collectedErrors.append(readableMessage(for: error))
        }

        obligations = makeObligations(payItems: payItems, receiveItems: receiveItems)
        errorMessage = collectedErrors.first
        isLoading = false
    }

    private func fetchBalancesResult(type: BalanceType) async -> Result<MeBalancesData, Error> {
        do {
            let response: APIResponse<MeBalancesData> = try await APIClient.shared.request(.meBalances(type: type))
            return .success(response.data)
        } catch {
            return .failure(error)
        }
    }

    private func makeObligations(payItems: [MeBalanceItem], receiveItems: [MeBalanceItem]) -> [Obligation] {
        let fallbackDate = ISO8601DateFormatter().string(from: Date())
        let payObligations = payItems.enumerated().map { index, item in
            item.asObligation(direction: .pay, fallbackId: index + 1, fallbackDate: fallbackDate)
        }
        let receiveObligations = receiveItems.enumerated().map { index, item in
            item.asObligation(direction: .receive, fallbackId: index + 100_000, fallbackDate: fallbackDate)
        }

        return (payObligations + receiveObligations)
            .sorted { lhs, rhs in
                let leftDate = DateParser.parse(lhs.createdAt) ?? .distantPast
                let rightDate = DateParser.parse(rhs.createdAt) ?? .distantPast
                return leftDate > rightDate
            }
    }

    private func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let message = apiError.errorDescription {
            return message
        }
        return error.localizedDescription
    }

    private func sectionTitle(for date: Date) -> String {
        if date == Date.distantPast { return "unknown_date".localized }

        return DateParser.shortDateLabel(from: date)
    }
}
