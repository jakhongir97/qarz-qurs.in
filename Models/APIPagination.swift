import Foundation

struct APIPagination: Decodable, Hashable {
    let currentPage: Int
    let perPage: Int
    let lastPage: Int
    let total: Int?
    let from: Int?
    let to: Int?
    let hasMorePages: Bool

    enum CodingKeys: String, CodingKey {
        case currentPage = "current_page"
        case perPage = "per_page"
        case lastPage = "last_page"
        case total
        case from
        case to
        case hasMorePages = "has_more_pages"
    }

    init(
        currentPage: Int,
        perPage: Int,
        lastPage: Int,
        total: Int?,
        from: Int?,
        to: Int?,
        hasMorePages: Bool? = nil
    ) {
        let normalizedCurrentPage = max(currentPage, 1)
        let normalizedLastPage = max(lastPage, normalizedCurrentPage)

        self.currentPage = normalizedCurrentPage
        self.perPage = max(perPage, 0)
        self.lastPage = normalizedLastPage
        self.total = total
        self.from = from
        self.to = to
        self.hasMorePages = hasMorePages ?? (normalizedCurrentPage < normalizedLastPage)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        currentPage = max(Self.decodeIntIfPresent(from: container, forKey: .currentPage) ?? 1, 1)
        perPage = max(Self.decodeIntIfPresent(from: container, forKey: .perPage) ?? 0, 0)
        let decodedLastPage = Self.decodeIntIfPresent(from: container, forKey: .lastPage)
        total = Self.decodeIntIfPresent(from: container, forKey: .total)
        from = Self.decodeIntIfPresent(from: container, forKey: .from)
        to = Self.decodeIntIfPresent(from: container, forKey: .to)
        if let decodedLastPage, decodedLastPage > 0 {
            lastPage = max(decodedLastPage, currentPage)
        } else if let total, perPage > 0 {
            let computedLastPage = Int(ceil(Double(total) / Double(perPage)))
            lastPage = max(computedLastPage, currentPage)
        } else {
            lastPage = currentPage
        }

        let explicitHasMore = Self.decodeBoolIfPresent(from: container, forKey: .hasMorePages)
        hasMorePages = explicitHasMore ?? (currentPage < lastPage)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    private static func decodeBoolIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Bool? {
        if let boolValue = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue != 0
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }
}
