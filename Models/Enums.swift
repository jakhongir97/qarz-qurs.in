
import Foundation

// MARK: - API Enum Models

func normalizedEnumKey(_ raw: String) -> String {
    raw
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: "-", with: "_")
        .replacingOccurrences(of: " ", with: "_")
        .uppercased()
}

/// Lenient wire-enum read, extending the idiom `Pair` already uses for `mode`
/// (Models/Pair.swift): an unknown enum value must cost the FIELD, not the row
/// or the screen — and must never masquerade as a known state, because these
/// are money states. Handoff §19.1 forbids hardcoding a value set the backend
/// owns, and §18 already announces a DISPUTED participant state this build does
/// not know; rendering that as "draft" or "active" would be a lie the user
/// acts on.
///
/// Three outcomes, told apart deliberately:
///  - a known value decodes as itself;
///  - an ABSENT or null key answers `absentDefault`, preserving each site's
///    historical `?? default` behavior for payloads that predate the key;
///  - a PRESENT but unrecognised value answers nil, so the UI renders its
///    neutral branch (no pill, no action buttons) instead of a specific state
///    the server never claimed.
extension KeyedDecodingContainer {
    func decodeLenientEnum<T: Decodable>(
        _ type: T.Type,
        forKey key: Key,
        absentDefault: T? = nil
    ) -> T? {
        guard contains(key), (try? decodeNil(forKey: key)) != true else {
            return absentDefault
        }
        return try? decode(T.self, forKey: key)
    }
}

func decodeEnumRawValue(from decoder: Decoder) throws -> (intValue: Int?, stringValue: String?) {
    let container = try decoder.singleValueContainer()
    if let intValue = try? container.decode(Int.self) {
        return (intValue, nil)
    }
    if let stringValue = try? container.decode(String.self) {
        return (Int(stringValue), stringValue)
    }

    throw DecodingError.typeMismatch(
        String.self,
        DecodingError.Context(
            codingPath: decoder.codingPath,
            debugDescription: "Expected enum raw value as Int or String."
        )
    )
}

enum UserStatus: Int, Codable {
    case active = 1
    case blocked = 2
    case suspended = 3
    case deleted = 4

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = UserStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "ACTIVE":
                self = .active
                return
            case "BLOCKED":
                self = .blocked
                return
            case "SUSPENDED":
                self = .suspended
                return
            case "DELETED":
                self = .deleted
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            UserStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported user status value.")
        )
    }
    
    var title: String {
        switch self {
        case .active: return "status_active".localized
        case .blocked: return "status_blocked".localized
        case .suspended: return "status_suspended".localized
        case .deleted: return "status_deleted".localized
        }
    }
}

enum GroupStatus: Int, Codable {
    case active = 1
    case archived = 2

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = GroupStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "ACTIVE":
                self = .active
                return
            case "ARCHIVED":
                self = .archived
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            GroupStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported group status value.")
        )
    }
    
    var title: String {
        switch self {
        case .active: return "status_active".localized
        case .archived: return "status_archived".localized
        }
    }
}

enum GroupRole: Int, Codable {
    case owner = 1
    case admin = 2
    case member = 3

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = GroupRole(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "OWNER":
                self = .owner
                return
            case "ADMIN":
                self = .admin
                return
            case "MEMBER":
                self = .member
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            GroupRole.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported group role value.")
        )
    }
    
    var title: String {
        switch self {
        case .owner: return "role_owner".localized
        case .admin: return "role_admin".localized
        case .member: return "role_member".localized
        }
    }
}

enum MemberStatus: Int, Codable {
    case invited = 1
    case active = 2
    case left = 3
    case removed = 4

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = MemberStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "INVITED":
                self = .invited
                return
            case "ACTIVE":
                self = .active
                return
            case "LEFT":
                self = .left
                return
            case "REMOVED":
                self = .removed
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            MemberStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported group member status value.")
        )
    }
}

enum ScopeType: Int, Codable {
    case group = 1
    case pair = 2

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ScopeType(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "GROUP":
                self = .group
                return
            case "PAIR":
                self = .pair
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ScopeType.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported scope type value.")
        )
    }

    var title: String {
        switch self {
        case .group: return "scope_group".localized
        case .pair: return "scope_pair".localized
        }
    }
}

enum SplitType: Int, Codable, CaseIterable {
    case equal = 1
    case custom = 2

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = SplitType(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "EQUAL", "EQUAL_SPLIT":
                self = .equal
                return
            case "CUSTOM", "CUSTOM_SPLIT":
                self = .custom
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            SplitType.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported split type value.")
        )
    }
    
    var title: String {
        switch self {
        case .equal: return "split_equal".localized
        case .custom: return "split_custom".localized
        }
    }
}

/// One half of `shared.record_status` — the enum debts and expenses now share
/// (handoff §0.0.11, §15.2). `debts.status` and `expenses.status` are gone from
/// `GET /enums`; the values below are the surviving numbering and `DebtStatus`
/// carries the identical set under its own case names.
///
/// The two types stay separate only because their case names differ where the
/// products' vocabularies do (`finalized` here, `active` there) and renaming
/// either would churn ~40 call sites for no wire gain. **Their raw values are
/// one enum on the server and must move together** — that is the whole lesson of
/// §0.0.11, where the same number meant *accepted* on one record and *rejected*
/// on its sibling.
enum ExpenseStatus: Int, Codable {
    case draft = 1
    case finalized = 2
    case settled = 3
    case closed = 4
    case partiallyAccepted = 5
    case approvalPending = 6
    case rejected = 7

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ExpenseStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DRAFT":
                self = .draft
                return
            case "ACTIVE", "FINALIZED":
                self = .finalized
                return
            case "SETTLED":
                self = .settled
                return
            case "CLOSED":
                self = .closed
                return
            case "PARTIALLY_ACCEPTED", "PARTIALLYACCEPTED":
                self = .partiallyAccepted
                return
            case "APPROVAL_PENDING", "APPROVALPENDING", "PENDING_APPROVAL":
                self = .approvalPending
                return
            case "REJECTED":
                self = .rejected
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ExpenseStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported expense status value.")
        )
    }
    
    var title: String {
        switch self {
        case .draft: return "expense_draft".localized
        case .finalized: return "expense_finalized".localized
        case .settled: return "expense_settled".localized
        case .closed: return "expense_closed".localized
        case .partiallyAccepted: return "expense_partially_accepted".localized
        case .approvalPending: return "expense_approval_pending".localized
        case .rejected: return "expense_rejected".localized
        }
    }
}

enum DebtFundingMode: Int, Codable, CaseIterable {
    case perMember = 1
    case totalTarget = 2
    
    var title: String {
        switch self {
        case .perMember: return "funding_per_member".localized
        case .totalTarget: return "funding_total_target".localized
        }
    }
}

/// The debt half of `shared.record_status` (handoff §0.0.11, §15.2). Same seven
/// numbers as `ExpenseStatus`, which is now a fact of the contract rather than a
/// coincidence — see the note there.
///
/// `4` used to be `CANCELLED`, a status no server code path could ever set
/// (§0.0.8). It is now `CLOSED`, and it means the exact opposite of what the old
/// name implied: a debt reaches it only *after* it is SETTLED, by the creator
/// filing it away through `POST …/debts/{debt}/close` (§0.0.12). Rendering it as
/// "Cancelled" would tell a creditor their paid-up debt had been called off.
enum DebtStatus: Int, Codable {
    case draft = 1
    case active = 2
    case settled = 3
    case closed = 4
    case partiallyAccepted = 5
    case approvalPending = 6
    case rejected = 7

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = DebtStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DRAFT":
                self = .draft
                return
            case "ACTIVE":
                self = .active
                return
            case "SETTLED":
                self = .settled
                return
            case "CLOSED":
                self = .closed
                return
            case "PARTIALLY_ACCEPTED", "PARTIALLYACCEPTED":
                self = .partiallyAccepted
                return
            case "APPROVAL_PENDING", "APPROVALPENDING", "PENDING_APPROVAL":
                self = .approvalPending
                return
            case "REJECTED":
                self = .rejected
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            DebtStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported debt status value.")
        )
    }
    
    var title: String {
        switch self {
        case .draft: return "debt_draft".localized
        case .active: return "debt_active".localized
        case .settled: return "debt_settled".localized
        case .closed: return "debt_closed".localized
        case .partiallyAccepted: return "debt_partially_accepted".localized
        case .approvalPending: return "debt_approval_pending".localized
        case .rejected: return "debt_rejected".localized
        }
    }
}
