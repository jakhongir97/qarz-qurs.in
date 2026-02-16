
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
        participants = try container.decodeIfPresent([ExpenseParticipant].self, forKey: .participants)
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
}

struct ExpenseParticipant: Codable, Identifiable, Hashable {
    let userId: Int
    let fullName: String?
    let shareAmount: Int?

    var id: Int { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
        case shareAmount = "share_amount"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        userId = try container.decode(Int.self, forKey: .userId)
        fullName = try container.decodeIfPresent(String.self, forKey: .fullName)
        shareAmount = try container.decodeMinorUnitsIfPresent(forKey: .shareAmount)
    }
}

struct ExpenseListResponse: Codable {
    let data: [Expense]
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

struct DebtListResponse: Codable {
    let data: [Debt]
}

struct DebtResponse: Codable {
    let data: Debt
}
