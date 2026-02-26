import Foundation

enum ObligationProjectionSupport {
    struct ProjectionResult {
        let obligations: [Obligation]
        let itemLookup: [Int: MeBalanceItem]
    }

    static func makeObligations(
        payItems: [MeBalanceItem],
        receiveItems: [MeBalanceItem],
        fallbackDate: Date = Date()
    ) -> ProjectionResult {
        let fallbackDateString = ISO8601DateFormatter().string(from: fallbackDate)

        let payProjections = payItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .pay,
                fallbackId: index + 1,
                fallbackDate: fallbackDateString
            )
            return (obligation: obligation, item: item)
        }

        let receiveProjections = receiveItems.enumerated().map { index, item in
            let obligation = item.asObligation(
                direction: .receive,
                fallbackId: index + 100_000,
                fallbackDate: fallbackDateString
            )
            return (obligation: obligation, item: item)
        }

        let sorted = (payProjections + receiveProjections)
            .map { projection in
                (
                    obligation: projection.obligation,
                    item: projection.item,
                    createdAt: DateParser.parse(projection.obligation.createdAt) ?? .distantPast
                )
            }
            .sorted { $0.createdAt > $1.createdAt }

        var seenIds = Set<Int>()
        var obligations: [Obligation] = []
        var itemLookup: [Int: MeBalanceItem] = [:]
        for entry in sorted where seenIds.insert(entry.obligation.id).inserted {
            obligations.append(entry.obligation)
            itemLookup[entry.obligation.id] = entry.item
        }

        return ProjectionResult(
            obligations: obligations,
            itemLookup: itemLookup
        )
    }
}
