import Foundation

enum PaginationSupport {
    struct Page<Item: Identifiable> {
        let items: [Item]
        let pagination: APIPagination?
        let totalCount: Int?

        init(items: [Item], pagination: APIPagination? = nil, totalCount: Int? = nil) {
            self.items = items
            self.pagination = pagination
            self.totalCount = totalCount
        }
    }

    static func appendUnique<Item: Identifiable>(
        _ incoming: [Item],
        to target: inout [Item],
        seenIDs: inout Set<Item.ID>
    ) -> Int where Item.ID: Hashable {
        var appended = 0
        for item in incoming where seenIDs.insert(item.id).inserted {
            target.append(item)
            appended += 1
        }
        return appended
    }

    static func appendUnique<Item: Identifiable>(
        _ incoming: [Item],
        to target: inout [Item]
    ) -> Int where Item.ID: Hashable {
        var seen = Set(target.map(\.id))
        return appendUnique(incoming, to: &target, seenIDs: &seen)
    }

    static func resolveHasMore(
        pagination: APIPagination?,
        fetchedCount: Int,
        appendedCount: Int,
        page: Int,
        pageSize: Int
    ) -> Bool {
        if let pagination {
            return pagination.hasMorePages
        }
        if page > 1, appendedCount == 0 {
            return false
        }
        return fetchedCount >= pageSize && fetchedCount > 0
    }

    static func resolveHasMoreForBalances(
        pagination: APIPagination?,
        totalCount: Int?,
        fetchedCount: Int,
        loadedCount: Int,
        pageSize: Int
    ) -> Bool {
        if let pagination {
            return pagination.hasMorePages
        }

        if let totalCount, totalCount >= 0 {
            return loadedCount < totalCount
        }

        return fetchedCount >= pageSize && fetchedCount > 0
    }

    static func collectAllPages<Item: Identifiable>(
        pageSize: Int,
        maxPages: Int,
        loadPage: (_ page: Int, _ perPage: Int) async throws -> Page<Item>
    ) async throws -> [Item] where Item.ID: Hashable {
        guard pageSize > 0, maxPages > 0 else { return [] }

        var merged: [Item] = []
        var seenIDs = Set<Item.ID>()
        var page = 1

        while page <= maxPages {
            let responsePage = try await loadPage(page, pageSize)
            let appendedCount = appendUnique(responsePage.items, to: &merged, seenIDs: &seenIDs)

            let hasMore: Bool
            if let totalCount = responsePage.totalCount, totalCount >= 0 {
                hasMore = merged.count < totalCount
            } else {
                hasMore = resolveHasMore(
                    pagination: responsePage.pagination,
                    fetchedCount: responsePage.items.count,
                    appendedCount: appendedCount,
                    page: page,
                    pageSize: pageSize
                )
            }

            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }
}
