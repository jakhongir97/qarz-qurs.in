import Foundation

struct MeBalanceItem: Decodable, Hashable, Identifiable {
    let obligationId: Int?
    let balanceType: BalanceType?
    let title: String?
    let sourceTitle: String?
    let scopeType: ScopeType?
    let scopeId: Int?
    let scopeTitle: String?
    let counterpartyUserId: Int?
    let counterpartyFullName: String?
    let totalAmount: Int?
    let paidAmount: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?
    let amount: Int?
    let remainingAmount: Int?
    let currencyCode: String?
    let sourceCurrencyCode: String?
    let payCurrencyCode: String?
    let status: ObligationStatus?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case balanceType = "type"
        case title
        case source
        case scope
        case counterparty
        case amounts
        case sourceType = "source_type"
        case sourceId = "source_id"
        case amount
        case remainingAmount = "remaining_amount"
        case remaining
        case amountLeft = "amount_left"
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
        case scopeTypeRaw = "scope_type"
        case scopeIdRaw = "scope_id"
        case status
        case createdAt = "created_at"
    }

    enum SourceKeys: String, CodingKey {
        case type, id, title
        case currencyCode = "currency_code"
    }

    enum ScopeKeys: String, CodingKey {
        case type, id, title
    }

    enum CounterpartyKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
    }

    enum AmountsKeys: String, CodingKey {
        case total
        case remaining
        case paid
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
    }

    var id: String {
        if let obligationId {
            return "\(balanceType?.rawValue ?? "unknown")-\(obligationId)"
        }
        let typePart = sourceType.map { "\($0.rawValue)" } ?? "0"
        let sourcePart = sourceId.map { "\($0)" } ?? "0"
        return "\(balanceType?.rawValue ?? "unknown")-\(typePart)-\(sourcePart)-\(createdAt ?? "na")-\(amount ?? 0)-\(remainingAmount ?? 0)"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = Self.decodeIntIfPresent(from: container, forKey: .obligationId)
        balanceType = try container.decodeIfPresent(BalanceType.self, forKey: .balanceType)
        title = try container.decodeIfPresent(String.self, forKey: .title)

        let sourceContainer = try? container.nestedContainer(keyedBy: SourceKeys.self, forKey: .source)
        let sourceCurrencyFromSourceContainer: String?
        if let sourceContainer {
            sourceType = MeBalanceItem.decodeSourceType(from: sourceContainer)
            sourceId = Self.decodeIntIfPresent(from: sourceContainer, forKey: .id)
            sourceTitle = try sourceContainer.decodeIfPresent(String.self, forKey: .title)
            sourceCurrencyFromSourceContainer = Self.decodeCurrencyCodeIfPresent(
                from: sourceContainer,
                forKey: .currencyCode
            )
        } else {
            sourceType = try container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
            sourceId = Self.decodeIntIfPresent(from: container, forKey: .sourceId)
            sourceTitle = nil
            sourceCurrencyFromSourceContainer = nil
        }

        let scopeContainer = try? container.nestedContainer(keyedBy: ScopeKeys.self, forKey: .scope)
        if let scopeContainer {
            scopeType = MeBalanceItem.decodeScopeType(from: scopeContainer)
            scopeId = Self.decodeIntIfPresent(from: scopeContainer, forKey: .id)
            scopeTitle = try scopeContainer.decodeIfPresent(String.self, forKey: .title)
        } else {
            scopeType = try container.decodeIfPresent(ScopeType.self, forKey: .scopeTypeRaw)
            scopeId = Self.decodeIntIfPresent(from: container, forKey: .scopeIdRaw)
            scopeTitle = nil
        }

        let counterpartyContainer = try? container.nestedContainer(keyedBy: CounterpartyKeys.self, forKey: .counterparty)
        if let counterpartyContainer {
            counterpartyUserId = Self.decodeIntIfPresent(from: counterpartyContainer, forKey: .userId)
            counterpartyFullName = try counterpartyContainer.decodeIfPresent(String.self, forKey: .fullName)
        } else {
            counterpartyUserId = nil
            counterpartyFullName = nil
        }

        let amountsContainer = try? container.nestedContainer(keyedBy: AmountsKeys.self, forKey: .amounts)
        let amountsCurrencyCode: String?
        let amountsSourceCurrencyCode: String?
        let amountsPayCurrencyCode: String?
        if let amountsContainer {
            totalAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .total)
            paidAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .paid)
            remainingAmount =
                (try? amountsContainer.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .currencyCode)
            amountsSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .sourceCurrencyCode)
            amountsPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .payCurrencyCode)
        } else {
            totalAmount = nil
            paidAmount = nil
            remainingAmount =
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = nil
            amountsSourceCurrencyCode = nil
            amountsPayCurrencyCode = nil
        }

        amount =
            (try? container.decodeMinorUnitsIfPresent(forKey: .amount)) ??
            totalAmount ??
            remainingAmount
        let topCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .currencyCode)
        let topSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .sourceCurrencyCode)
        let topPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .payCurrencyCode)
        currencyCode = amountsCurrencyCode
            ?? sourceCurrencyFromSourceContainer
            ?? topCurrencyCode
        sourceCurrencyCode = amountsSourceCurrencyCode
            ?? topSourceCurrencyCode
            ?? currencyCode
        payCurrencyCode = amountsPayCurrencyCode
            ?? topPayCurrencyCode
        status = try container.decodeIfPresent(ObligationStatus.self, forKey: .status)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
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

    private static func decodeCurrencyCodeIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> String? {
        if let rawValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return MoneyCodec.normalizedCurrencyCode(rawValue)
        }
        return nil
    }

    private static func decodeSourceType(from container: KeyedDecodingContainer<SourceKeys>) -> ObligationSourceType? {
        if let typed = try? container.decode(ObligationSourceType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ObligationSourceType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            if let asInt = Int(rawString), let mapped = ObligationSourceType(rawValue: asInt) {
                return mapped
            }
            switch rawString.lowercased() {
            case "debt":
                return .debt
            case "expense":
                return .expense
            case "expense_bundle", "bundle", "expensebundle":
                return .expenseBundle
            default:
                return nil
            }
        }
        return nil
    }

    private static func decodeScopeType(from container: KeyedDecodingContainer<ScopeKeys>) -> ScopeType? {
        if let typed = try? container.decode(ScopeType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ScopeType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            switch rawString.lowercased() {
            case "group":
                return .group
            case "pair":
                return .pair
            default:
                return nil
            }
        }
        return nil
    }
}

extension MeBalanceItem {
    var displayCurrencyCode: String? {
        MoneyCodec.normalizedCurrencyCode(currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(payCurrencyCode)
    }

    var quickPayResolvedSourceType: ObligationSourceType? {
        if let sourceType {
            return sourceType
        }

        let normalizedParts = [sourceTitle, title]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map {
                $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    .lowercased()
            }

        guard !normalizedParts.isEmpty else {
            return nil
        }

        let haystack = normalizedParts.joined(separator: " ")
        if haystack.contains("debt") || haystack.contains("loan") || haystack.contains("qarz") {
            return .debt
        }
        if haystack.contains("bundle") || haystack.contains("expense_bundle") {
            return .expenseBundle
        }
        if haystack.contains("expense") || haystack.contains("xarajat") {
            return .expense
        }
        return nil
    }
}

extension MeBalanceItem {
    func asObligation(direction: BalanceType, fallbackId: Int, fallbackDate: String) -> Obligation {
        let resolvedType = sourceType ?? .debt
        let resolvedSourceId = sourceId ?? fallbackId
        let rawAmount = remainingAmount ?? amount ?? 0
        let signedAmount = direction == .pay ? -abs(rawAmount) : abs(rawAmount)

        let obligationIdBase: Int
        if let backendObligationId = obligationId, backendObligationId > 0 {
            obligationIdBase = backendObligationId
        } else {
            let normalizedSourceId = max(resolvedSourceId, 0)
            let sourceBasedId = (resolvedType.rawValue * 1_000_000) + normalizedSourceId
            let normalizedFallbackId = max(fallbackId, 1)
            obligationIdBase = sourceBasedId + normalizedFallbackId
        }

        let obligationId = direction == .pay ? obligationIdBase : obligationIdBase + 500_000_000

        return Obligation(
            id: obligationId,
            sourceType: resolvedType,
            sourceId: resolvedSourceId,
            scopeId: nil,
            payerId: nil,
            recipientId: nil,
            amount: MoneyCodec.decimalString(fromMinorUnits: signedAmount),
            currencyCode: displayCurrencyCode,
            status: status ?? .open,
            createdAt: createdAt ?? fallbackDate
        )
    }
}
