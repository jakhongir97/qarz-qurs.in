
import Foundation

struct APIResponse<T: Decodable>: Decodable {
    let data: T
}

enum CurrencyMinorUnitsSupport {
    static func decodeIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        if let stringMap = try? container.decode([String: String].self, forKey: key) {
            return normalized(from: stringMap)
        }
        if let intMap = try? container.decode([String: Int].self, forKey: key) {
            return normalized(from: intMap)
        }
        if let doubleMap = try? container.decode([String: Double].self, forKey: key) {
            return normalized(from: doubleMap)
        }

        return nil
    }

    static func normalized(from values: [String: String]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode),
                  let amount = MoneyCodec.minorUnits(fromMajorString: rawAmount) else {
                continue
            }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    static func normalized(from values: [String: Int]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, amount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    static func normalized(from values: [String: Double]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = MoneyCodec.minorUnits(fromMajorDecimal: Decimal(rawAmount))
        }
        return normalized.isEmpty ? nil : normalized
    }
}

struct FlexibleListPayload<Element: Decodable>: Decodable {
    let items: [Element]
    let pagination: APIPagination?

    private enum CodingKeys: String, CodingKey {
        case data
        case items
        case pagination
        case currentPage = "current_page"
        case perPage = "per_page"
        case lastPage = "last_page"
        case total
        case from
        case to
        case hasMorePages = "has_more_pages"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let directData = try? container.decode([Element].self, forKey: .data) {
            items = directData
            pagination = Self.decodePagination(from: container)
            return
        }

        if let nestedData = try? container.decode(NestedCollection<Element>.self, forKey: .data) {
            items = nestedData.items
            pagination = nestedData.pagination ?? Self.decodePagination(from: container)
            return
        }

        if let directItems = try? container.decode([Element].self, forKey: .items) {
            items = directItems
            pagination = Self.decodePagination(from: container)
            return
        }

        let fallback = try NestedCollection<Element>(from: decoder)
        items = fallback.items
        pagination = fallback.pagination
    }

    private static func decodePagination(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> APIPagination? {
        if let pagination = try? container.decodeIfPresent(APIPagination.self, forKey: .pagination) {
            return pagination
        }

        let currentPage = decodeIntIfPresent(from: container, forKey: .currentPage)
        let perPage = decodeIntIfPresent(from: container, forKey: .perPage)
        let lastPage = decodeIntIfPresent(from: container, forKey: .lastPage)
        let total = decodeIntIfPresent(from: container, forKey: .total)
        let from = decodeIntIfPresent(from: container, forKey: .from)
        let to = decodeIntIfPresent(from: container, forKey: .to)
        let hasMorePages = decodeBoolIfPresent(from: container, forKey: .hasMorePages)

        guard currentPage != nil || perPage != nil || lastPage != nil || total != nil || hasMorePages != nil else {
            return nil
        }

        return APIPagination(
            currentPage: currentPage ?? 1,
            perPage: perPage ?? 0,
            lastPage: lastPage ?? (currentPage ?? 1),
            total: total,
            from: from,
            to: to,
            hasMorePages: hasMorePages
        )
    }

    fileprivate static func decodeIntIfPresent<K: CodingKey>(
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

    fileprivate static func decodeBoolIfPresent<K: CodingKey>(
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

/// A row that answers nil instead of throwing.
///
/// `[Element]` decoding is all-or-nothing, so one unreadable obligation used to
/// fail the whole array and fall through to the `?? []` last resort below —
/// presenting a money list that has rows in it as empty, which reads as "nobody
/// owes you anything". Decoded behind this wrapper, a bad row costs only itself.
struct LenientElement<Element: Decodable>: Decodable {
    let value: Element?

    init(from decoder: Decoder) throws {
        value = try? Element(from: decoder)
    }
}

/// Internal rather than private since PairHistoryResponse (Models/Pair.swift)
/// decodes the merged timeline through the same rule.
enum LenientArrayDecoding {
    /// Strict first: a clean page is the common case and must not pay for the
    /// fallback. Nil still means "this key holds no array", so the caller's
    /// shape-probing order is unchanged.
    static func decode<Element: Decodable, K: CodingKey>(
        _ elementType: Element.Type,
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> [Element]? {
        if let strict = try? container.decode([Element].self, forKey: key) {
            return strict
        }
        guard let lenient = try? container.decode([LenientElement<Element>].self, forKey: key) else {
            return nil
        }
        return lenient.compactMap(\.value)
    }
}

private struct NestedCollection<Element: Decodable>: Decodable {
    let items: [Element]
    let pagination: APIPagination?

    private enum CodingKeys: String, CodingKey {
        case data
        case items
        case pagination
        case currentPage = "current_page"
        case perPage = "per_page"
        case lastPage = "last_page"
        case total
        case from
        case to
        case hasMorePages = "has_more_pages"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = LenientArrayDecoding.decode(Element.self, from: container, forKey: .items)
            ?? LenientArrayDecoding.decode(Element.self, from: container, forKey: .data)
            ?? []

        if let nestedPagination = try? container.decodeIfPresent(APIPagination.self, forKey: .pagination) {
            pagination = nestedPagination
            return
        }

        let currentPage = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .currentPage)
        let perPage = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .perPage)
        let lastPage = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .lastPage)
        let total = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .total)
        let from = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .from)
        let to = FlexibleListPayload<Element>.decodeIntIfPresent(from: container, forKey: .to)
        let hasMorePages = FlexibleListPayload<Element>.decodeBoolIfPresent(from: container, forKey: .hasMorePages)

        if currentPage != nil || perPage != nil || lastPage != nil || total != nil || hasMorePages != nil {
            pagination = APIPagination(
                currentPage: currentPage ?? 1,
                perPage: perPage ?? 0,
                lastPage: lastPage ?? (currentPage ?? 1),
                total: total,
                from: from,
                to: to,
                hasMorePages: hasMorePages
            )
        } else {
            pagination = nil
        }
    }
}
