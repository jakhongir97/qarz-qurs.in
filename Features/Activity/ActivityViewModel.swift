import Foundation

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var obligations: [Obligation] = [] {
        didSet {
            sections = makeSections(from: obligations)
        }
    }
    @Published private(set) var sections: [ActivitySection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    struct ActivitySection: Identifiable {
        let id: String
        let title: String
        let date: Date
        let items: [Obligation]
    }

    func fetchObligations(forceRefresh: Bool = false) async {
        isLoading = true
        errorMessage = nil

        async let payBalancesResult = fetchBalancesResult(type: .pay, forceRefresh: forceRefresh)
        async let receiveBalancesResult = fetchBalancesResult(type: .receive, forceRefresh: forceRefresh)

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
        errorMessage = obligations.isEmpty ? collectedErrors.first : nil
        isLoading = false
    }

    private func fetchBalancesResult(type: BalanceType, forceRefresh: Bool) async -> Result<MeBalancesData, Error> {
        await MeBalancesRepository.shared.fetch(type: type, forceRefresh: forceRefresh)
    }

    private func makeObligations(payItems: [MeBalanceItem], receiveItems: [MeBalanceItem]) -> [Obligation] {
        let fallbackDate = ISO8601DateFormatter().string(from: Date())
        let payObligations = payItems.enumerated().map { index, item in
            item.asObligation(direction: .pay, fallbackId: index + 1, fallbackDate: fallbackDate)
        }
        let receiveObligations = receiveItems.enumerated().map { index, item in
            item.asObligation(direction: .receive, fallbackId: index + 100_000, fallbackDate: fallbackDate)
        }

        let combined = payObligations + receiveObligations
        let dated = combined.map { obligation in
            (obligation, DateParser.parse(obligation.createdAt) ?? .distantPast)
        }

        let sorted = dated
            .sorted { $0.1 > $1.1 }
            .map(\.0)

        var seenIds = Set<Int>()
        return sorted.filter { seenIds.insert($0.id).inserted }
    }

    private func makeSections(from obligations: [Obligation]) -> [ActivitySection] {
        let calendar = Calendar.current
        var grouped: [Date: [(obligation: Obligation, createdAt: Date)]] = [:]

        for obligation in obligations {
            let createdAt = DateParser.parse(obligation.createdAt) ?? .distantPast
            let day = createdAt == .distantPast ? .distantPast : calendar.startOfDay(for: createdAt)
            grouped[day, default: []].append((obligation: obligation, createdAt: createdAt))
        }

        return grouped.map { day, pairs in
            let sortedItems = pairs
                .sorted { $0.createdAt > $1.createdAt }
                .map(\.obligation)

            return ActivitySection(
                id: "\(day.timeIntervalSince1970)",
                title: sectionTitle(for: day),
                date: day,
                items: sortedItems
            )
        }
        .sorted { $0.date > $1.date }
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
