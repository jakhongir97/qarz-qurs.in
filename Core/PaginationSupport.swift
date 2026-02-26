import Foundation

enum PaginationSupport {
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
}
