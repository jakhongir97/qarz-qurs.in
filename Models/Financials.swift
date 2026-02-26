
import Foundation

// MARK: - Debt Mode

enum DebtMode: Int, Codable, CaseIterable {
    case collectOnly = 1
    case repayExact = 2

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = DebtMode(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "COLLECT_ONLY", "COLLECTONLY", "PER_MEMBER":
                self = .collectOnly
                return
            case "REPAY_EXACT", "REPAYEXACT", "TOTAL_TARGET":
                self = .repayExact
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            DebtMode.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported debt mode value.")
        )
    }
    
    var title: String {
        switch self {
        case .collectOnly: return "debt_mode_collect_only".localized
        case .repayExact: return "debt_mode_repay_exact".localized
        }
    }
}

// MARK: - Expense

struct Expense: Codable, Identifiable, Hashable {
    let id: Int
    let scopeType: ScopeType?
    let scopeId: Int
    let creatorId: Int
    let bundleId: Int?
    let title: String
    let note: String?
    let currencyCode: String?
    let status: ExpenseStatus
    let splitType: SplitType
    let plannedAmount: Int
    let totalPaid: Int
    let remainingAmount: Int?
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String?
    let participants: [ExpenseParticipant]?
    let obligations: [ObligationSnapshot]?

    var groupId: Int { scopeId }
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status, participants, obligations
        case shares
        case participantIds = "participant_ids"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case groupId = "group_id"
        case creatorId = "creator_id"
        case bundleId = "bundle_id"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case plannedAmount = "planned_amount"
        case totalPaid = "total_paid"
        case remainingAmount = "remaining_amount"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        scopeType = try container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
            ?? container.decodeIfPresent(Int.self, forKey: .groupId)
            ?? 0
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId) ?? 0
        bundleId = try container.decodeIfPresent(Int.self, forKey: .bundleId)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        note = try container.decodeIfPresent(String.self, forKey: .note)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        status = try container.decodeIfPresent(ExpenseStatus.self, forKey: .status) ?? .draft
        splitType = try container.decodeIfPresent(SplitType.self, forKey: .splitType) ?? .equal
        plannedAmount = try container.decodeMinorUnitsIfPresent(forKey: .plannedAmount) ?? 0
        totalPaid = try container.decodeMinorUnitsIfPresent(forKey: .totalPaid) ?? 0
        remainingAmount = try container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)
        finalizedAt = try container.decodeIfPresent(String.self, forKey: .finalizedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        participants = Self.decodeParticipants(from: container)
        obligations = try container.decodeIfPresent([ObligationSnapshot].self, forKey: .obligations)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encode(creatorId, forKey: .creatorId)
        try container.encodeIfPresent(bundleId, forKey: .bundleId)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encode(status, forKey: .status)
        try container.encode(splitType, forKey: .splitType)
        try container.encodeMinorUnits(plannedAmount, forKey: .plannedAmount)
        try container.encodeMinorUnits(totalPaid, forKey: .totalPaid)
        try container.encodeMinorUnitsIfPresent(remainingAmount, forKey: .remainingAmount)
        try container.encodeIfPresent(finalizedAt, forKey: .finalizedAt)
        try container.encodeIfPresent(settledAt, forKey: .settledAt)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(participants, forKey: .participants)
        try container.encodeIfPresent(obligations, forKey: .obligations)
    }

    private static func decodeParticipants(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> [ExpenseParticipant]? {
        if let objectParticipants = try? container.decode([ExpenseParticipant].self, forKey: .participants) {
            return objectParticipants
        }
        if let shareParticipants = try? container.decode([ExpenseParticipant].self, forKey: .shares) {
            return shareParticipants
        }

        if let rawIds = try? container.decode([Int].self, forKey: .participants) {
            let unique = Array(Set(rawIds)).sorted()
            return unique.map { ExpenseParticipant(userId: $0, fullName: nil, shareAmount: nil) }
        }

        if let rawIds = try? container.decode([String].self, forKey: .participants) {
            let parsed = rawIds.compactMap(parseParticipantId)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let participantIds = try? container.decode([Int].self, forKey: .participantIds) {
            return participants(from: participantIds)
        }

        if let participantIds = try? container.decode([String].self, forKey: .participantIds) {
            let parsed = participantIds.compactMap(parseParticipantId)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let raw = try? container.decode(String.self, forKey: .participants) {
            let parsed = parseParticipantIds(from: raw)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let raw = try? container.decode(String.self, forKey: .participantIds) {
            let parsed = parseParticipantIds(from: raw)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let singleParticipantId = try? container.decode(Int.self, forKey: .participantIds) {
            return participants(from: [singleParticipantId])
        }

        if let singleParticipantRaw = try? container.decode(String.self, forKey: .participantIds),
           let singleParticipantId = parseParticipantId(singleParticipantRaw) {
            return participants(from: [singleParticipantId])
        }

        return nil
    }

    private static func participants(from userIds: [Int]) -> [ExpenseParticipant] {
        let unique = Array(Set(userIds)).sorted()
        return unique.map { ExpenseParticipant(userId: $0, fullName: nil, shareAmount: nil) }
    }

    private static func parseParticipantId(_ raw: String) -> Int? {
        Int(raw.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static func parseParticipantIds(from raw: String) -> [Int] {
        raw
            .split(whereSeparator: { !$0.isNumber })
            .compactMap { Int($0) }
    }
}

struct ExpenseParticipant: Codable, Identifiable, Hashable {
    let userId: Int
    let fullName: String?
    let shareAmount: Int?

    var id: Int { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
        case name
        case shareAmount = "share_amount"
        case user
    }

    private enum UserKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
    }

    init(from decoder: Decoder) throws {
        if let singleContainer = try? decoder.singleValueContainer() {
            if let rawInt = try? singleContainer.decode(Int.self) {
                userId = rawInt
                fullName = nil
                shareAmount = nil
                return
            }

            if let rawString = try? singleContainer.decode(String.self),
               let parsed = Int(rawString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                userId = parsed
                fullName = nil
                shareAmount = nil
                return
            }
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let userContainer = try? container.nestedContainer(keyedBy: UserKeys.self, forKey: .user)

        userId =
            (try? container.decode(Int.self, forKey: .userId)) ??
            (try? container.decode(Int.self, forKey: .id)) ??
            (try? userContainer?.decode(Int.self, forKey: .id)) ??
            0

        let directFullName = try container.decodeIfPresent(String.self, forKey: .fullName)
        let nestedFullName = try userContainer?.decodeIfPresent(String.self, forKey: .fullName)
        let directFirstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        let directLastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        let nestedFirstName = try userContainer?.decodeIfPresent(String.self, forKey: .firstName)
        let nestedLastName = try userContainer?.decodeIfPresent(String.self, forKey: .lastName)
        let plainName = try container.decodeIfPresent(String.self, forKey: .name)

        fullName = Self.composeFullName(
            preferredFullName: directFullName ?? nestedFullName ?? plainName,
            firstName: directFirstName ?? nestedFirstName,
            lastName: directLastName ?? nestedLastName
        )
        shareAmount = try container.decodeMinorUnitsIfPresent(forKey: .shareAmount)
    }

    init(userId: Int, fullName: String?, shareAmount: Int?) {
        self.userId = userId
        self.fullName = fullName
        self.shareAmount = shareAmount
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)
        try container.encodeIfPresent(fullName, forKey: .fullName)
        try container.encodeMinorUnitsIfPresent(shareAmount, forKey: .shareAmount)
    }

    private static func composeFullName(
        preferredFullName: String?,
        firstName: String?,
        lastName: String?
    ) -> String? {
        if let preferred = cleanName(preferredFullName) {
            return preferred
        }

        let parts = [firstName, lastName].compactMap { cleanName($0) }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " ")
    }

    private static func cleanName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct ExpenseListResponse: Decodable {
    let data: [Expense]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Expense>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct ExpenseResponse: Codable {
    let data: Expense
}

// MARK: - Debt

struct Debt: Codable, Identifiable, Hashable {
    let id: Int
    let scopeType: ScopeType?
    let scopeId: Int
    let creatorId: Int
    let borrowerId: Int
    let title: String
    let note: String?
    let currencyCode: String?
    let mode: DebtMode
    let splitType: SplitType?
    let perMemberAmount: String?
    let targetAmount: String?
    let status: DebtStatus
    let finalizedAmount: String?
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String?
    let participants: [DebtParticipant]?
    let obligations: [ObligationSnapshot]?

    var groupId: Int { scopeId }
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status, mode, participants, obligations
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case groupId = "group_id"
        case creatorId = "creator_id"
        case borrowerId = "borrower_id"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case perMemberAmount = "per_member_amount"
        case targetAmount = "target_amount"
        case finalizedAmount = "finalized_amount"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        scopeType = try container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
            ?? container.decodeIfPresent(Int.self, forKey: .groupId)
            ?? 0
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId) ?? 0
        borrowerId = try container.decodeIfPresent(Int.self, forKey: .borrowerId) ?? 0
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        note = try container.decodeIfPresent(String.self, forKey: .note)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        mode = try container.decodeIfPresent(DebtMode.self, forKey: .mode) ?? .collectOnly
        splitType = try container.decodeIfPresent(SplitType.self, forKey: .splitType)
        perMemberAmount = try container.decodeIfPresent(String.self, forKey: .perMemberAmount)
        targetAmount = try container.decodeIfPresent(String.self, forKey: .targetAmount)
        status = try container.decodeIfPresent(DebtStatus.self, forKey: .status) ?? .draft
        finalizedAmount = try container.decodeIfPresent(String.self, forKey: .finalizedAmount)
        finalizedAt = try container.decodeIfPresent(String.self, forKey: .finalizedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        participants = try container.decodeIfPresent([DebtParticipant].self, forKey: .participants)
        obligations = try container.decodeIfPresent([ObligationSnapshot].self, forKey: .obligations)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encode(creatorId, forKey: .creatorId)
        try container.encode(borrowerId, forKey: .borrowerId)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(splitType, forKey: .splitType)
        try container.encodeIfPresent(perMemberAmount, forKey: .perMemberAmount)
        try container.encodeIfPresent(targetAmount, forKey: .targetAmount)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(finalizedAmount, forKey: .finalizedAmount)
        try container.encodeIfPresent(finalizedAt, forKey: .finalizedAt)
        try container.encodeIfPresent(settledAt, forKey: .settledAt)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(participants, forKey: .participants)
        try container.encodeIfPresent(obligations, forKey: .obligations)
    }
}

struct DebtParticipant: Codable, Identifiable, Hashable {
    var id: Int { userId }
    let userId: Int
    let fullName: String?
    let plannedAmount: String?
    let status: ParticipantStatus
    
    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
        case plannedAmount = "planned_amount"
        case status
    }
}

struct ObligationSnapshot: Codable, Identifiable, Hashable {
    let id: Int
    let creditorId: Int?
    let debtorId: Int?
    let fromUserId: Int?
    let toUserId: Int?
    let currencyCode: String?
    let amount: Int
    let amountPaid: Int?
    let remainingAmount: Int?
    let status: ObligationStatus
    let settledAt: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, amount, status
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case fromUserId = "from_user_id"
        case toUserId = "to_user_id"
        case currencyCode = "currency_code"
        case amountPaid = "amount_paid"
        case remainingAmount = "remaining_amount"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        fromUserId = try container.decodeIfPresent(Int.self, forKey: .fromUserId)
        toUserId = try container.decodeIfPresent(Int.self, forKey: .toUserId)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        amount = try container.decodeMinorUnits(forKey: .amount)
        amountPaid = try container.decodeMinorUnitsIfPresent(forKey: .amountPaid)
        remainingAmount = try container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)
        status = try container.decodeIfPresent(ObligationStatus.self, forKey: .status) ?? .open
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
    }
}

enum ParticipantStatus: Int, Codable {
    case pending = 1
    case fulfilled = 2
    case accepted = 3
    case rejected = 4

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ParticipantStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "PENDING":
                self = .pending
                return
            case "FULFILLED":
                self = .fulfilled
                return
            case "ACCEPTED":
                self = .accepted
                return
            case "REJECTED":
                self = .rejected
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ParticipantStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported participant status value.")
        )
    }
}

struct DebtListResponse: Decodable {
    let data: [Debt]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Debt>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct DebtResponse: Codable {
    let data: Debt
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
        items = (try? container.decode([Element].self, forKey: .items))
            ?? (try? container.decode([Element].self, forKey: .data))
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
