
import Foundation

// MARK: - API Enum Models

enum UserStatus: Int, Codable {
    case active = 1
    case blocked = 2
    case suspended = 3
    case deleted = 4
    
    var title: String {
        switch self {
        case .active: return "Active"
        case .blocked: return "Blocked"
        case .suspended: return "Suspended"
        case .deleted: return "Deleted"
        }
    }
}

enum GroupStatus: Int, Codable {
    case active = 1
    case archived = 2
    
    var title: String {
        switch self {
        case .active: return "Active"
        case .archived: return "Archived"
        }
    }
}

enum GroupRole: Int, Codable {
    case owner = 1
    case admin = 2
    case member = 3
    
    var title: String {
        switch self {
        case .owner: return "Owner"
        case .admin: return "Admin"
        case .member: return "Member"
        }
    }
}

enum MemberStatus: Int, Codable {
    case invited = 1
    case active = 2
    case left = 3
    case removed = 4
}

enum ScopeType: Int, Codable {
    case group = 1
    case pair = 2

    var title: String {
        switch self {
        case .group: return "Group"
        case .pair: return "Pair"
        }
    }
}

enum SplitType: Int, Codable, CaseIterable {
    case equal = 1
    case custom = 2
    
    var title: String {
        switch self {
        case .equal: return "Equal Split"
        case .custom: return "Custom Split"
        }
    }
}

enum ExpenseStatus: Int, Codable {
    case draft = 1
    case finalized = 2
    case settled = 3
    case closed = 4
    
    var title: String {
        switch self {
        case .draft: return "Draft"
        case .finalized: return "Finalized"
        case .settled: return "Settled"
        case .closed: return "Closed"
        }
    }
}

enum DebtFundingMode: Int, Codable, CaseIterable {
    case perMember = 1
    case totalTarget = 2
    
    var title: String {
        switch self {
        case .perMember: return "Per Member"
        case .totalTarget: return "Total Target"
        }
    }
}

enum DebtStatus: Int, Codable {
    case draft = 1
    case active = 2
    case settled = 3
    case cancelled = 4
    
    var title: String {
        switch self {
        case .draft: return "Draft"
        case .active: return "Active"
        case .settled: return "Settled"
        case .cancelled: return "Cancelled"
        }
    }
}
