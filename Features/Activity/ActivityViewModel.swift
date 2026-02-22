import Foundation

@MainActor
class ActivityViewModel: ObservableObject {
    @Published var obligations: [Obligation] = [] {
        didSet {
            sections = makeSections(from: obligations)
        }
    }
    @Published private(set) var itemByObligationID: [Int: MeBalanceItem] = [:]
    @Published private(set) var sections: [ActivitySection] = []
    @Published var isLoading = false
    @Published var isLoadingMore = false
    @Published var errorMessage: String?

    private let pageSize = 20
    private var payItems: [MeBalanceItem] = []
    private var receiveItems: [MeBalanceItem] = []
    private var nextPageByType: [BalanceType: Int] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, 1) }
    )
    private var hasMoreByType: [BalanceType: Bool] = Dictionary(
        uniqueKeysWithValues: BalanceType.allCases.map { ($0, true) }
    )

    struct ActivitySection: Identifiable {
        let id: String
        let title: String
        let date: Date
        let items: [Obligation]
    }

    func fetchObligations(forceRefresh: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        resetPagination()
        let collectedErrors = await fetchNextPages(forceRefresh: forceRefresh)
        errorMessage = obligations.isEmpty ? collectedErrors.first : nil
    }

    func loadMoreIfNeeded(currentItemID: Int, lastVisibleItemID: Int?) async {
        guard let lastVisibleItemID, currentItemID == lastVisibleItemID else { return }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoading, !isLoadingMore else { return }
        guard hasMoreByType.values.contains(true) else { return }

        isLoadingMore = true
        defer { isLoadingMore = false }

        let previousCount = obligations.count
        let collectedErrors = await fetchNextPages(forceRefresh: false)
        if obligations.count == previousCount, let firstError = collectedErrors.first {
            errorMessage = firstError
        }
    }

    private func fetchNextPages(forceRefresh: Bool) async -> [String] {
        var collectedErrors: [String] = []

        for type in BalanceType.allCases {
            guard hasMoreByType[type] == true else { continue }

            let page = max(nextPageByType[type] ?? 1, 1)
            let result = await fetchBalancesPageResult(
                type: type,
                page: page,
                perPage: pageSize,
                forceRefresh: forceRefresh && page == 1
            )

            switch result {
            case .success(let data):
                applyPage(data, for: type, requestedPage: page)
            case .failure(let error):
                collectedErrors.append(readableMessage(for: error))
            }
        }

        let merged = makeObligations(payItems: payItems, receiveItems: receiveItems)
        obligations = merged.obligations
        itemByObligationID = merged.itemLookup
        return collectedErrors
    }

    private func applyPage(_ data: MeBalancesData, for type: BalanceType, requestedPage: Int) {
        let incomingItems = data.items
        let previousCount: Int

        switch type {
        case .pay:
            previousCount = payItems.count
            if requestedPage == 1 {
                payItems = incomingItems
            } else {
                appendUnique(incomingItems, to: &payItems)
            }
        case .receive:
            previousCount = receiveItems.count
            if requestedPage == 1 {
                receiveItems = incomingItems
            } else {
                appendUnique(incomingItems, to: &receiveItems)
            }
        }

        let loadedCount: Int
        switch type {
        case .pay:
            loadedCount = payItems.count
        case .receive:
            loadedCount = receiveItems.count
        }

        let appendedCount = max(loadedCount - previousCount, 0)
        var hasMore = resolveHasMore(
            data: data,
            loadedCount: loadedCount,
            fetchedCount: incomingItems.count
        )
        if requestedPage > 1, appendedCount == 0 {
            hasMore = false
        }

        hasMoreByType[type] = hasMore
        nextPageByType[type] = requestedPage + 1
    }

    private func appendUnique(_ incoming: [MeBalanceItem], to target: inout [MeBalanceItem]) {
        var seen = Set(target.map(\.id))
        for item in incoming where seen.insert(item.id).inserted {
            target.append(item)
        }
    }

    private func resolveHasMore(data: MeBalancesData, loadedCount: Int, fetchedCount: Int) -> Bool {
        if let pagination = data.pagination {
            return pagination.hasMorePages
        }

        if let totalCount = data.itemsCount, totalCount >= 0 {
            return loadedCount < totalCount
        }

        return fetchedCount >= pageSize && fetchedCount > 0
    }

    private func resetPagination() {
        payItems = []
        receiveItems = []
        itemByObligationID = [:]
        for type in BalanceType.allCases {
            nextPageByType[type] = 1
            hasMoreByType[type] = true
        }
    }

    private func fetchBalancesPageResult(
        type: BalanceType,
        page: Int,
        perPage: Int,
        forceRefresh: Bool
    ) async -> Result<MeBalancesData, Error> {
        do {
            let response: APIResponse<MeBalancesData> = try await APIClient.shared.request(
                .meBalances(type: type, page: page, perPage: perPage)
            )
            return .success(response.data)
        } catch {
            if !forceRefresh, page == 1 {
                return await MeBalancesRepository.shared.fetch(
                    type: type,
                    forceRefresh: false,
                    page: page,
                    perPage: perPage
                )
            }
            return .failure(error)
        }
    }

    func item(for obligationID: Int) -> MeBalanceItem? {
        itemByObligationID[obligationID]
    }

    private func makeObligations(
        payItems: [MeBalanceItem],
        receiveItems: [MeBalanceItem]
    ) -> (obligations: [Obligation], itemLookup: [Int: MeBalanceItem]) {
        let fallbackDate = ISO8601DateFormatter().string(from: Date())
        let payProjections = payItems.enumerated().map { index, item in
            let obligation = item.asObligation(direction: .pay, fallbackId: index + 1, fallbackDate: fallbackDate)
            return (obligation: obligation, item: item)
        }
        let receiveProjections = receiveItems.enumerated().map { index, item in
            let obligation = item.asObligation(direction: .receive, fallbackId: index + 100_000, fallbackDate: fallbackDate)
            return (obligation: obligation, item: item)
        }

        let combined = payProjections + receiveProjections
        let dated = combined.map { projection in
            (
                obligation: projection.obligation,
                item: projection.item,
                createdAt: DateParser.parse(projection.obligation.createdAt) ?? .distantPast
            )
        }

        let sorted = dated
            .sorted { $0.createdAt > $1.createdAt }

        var seenIds = Set<Int>()
        var obligations: [Obligation] = []
        var itemLookup: [Int: MeBalanceItem] = [:]
        for entry in sorted where seenIds.insert(entry.obligation.id).inserted {
            obligations.append(entry.obligation)
            itemLookup[entry.obligation.id] = entry.item
        }

        return (obligations: obligations, itemLookup: itemLookup)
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
