
import Foundation

struct APIEndpoints {
    static let baseURL = "https://qarz-qurs.uz/api" // Production
    
    enum Path {
        case requestOTP
        case verifyOTP
        case me
        case users
        case groups
        case group(id: Int)
        case groupMembers(groupId: Int)
        case listExpenses(groupId: Int)
        case createExpense(groupId: Int)
        case listDebts(groupId: Int)
        case createDebt(groupId: Int)
        case debtDetails(groupId: Int, debtId: Int)
        case contribute(groupId: Int, debtId: Int)
        case finalizeFunding(groupId: Int, debtId: Int)
        case repay(groupId: Int, debtId: Int)
        case listBundles(groupId: Int)
        case createBundle(groupId: Int)
        case bundle(groupId: Int, bundleId: Int)
        
        var string: String {
            switch self {
            case .requestOTP: return "/auth/request-otp"
            case .verifyOTP: return "/auth/verify-otp"
            case .me: return "/me"
            case .users: return "/users"
            case .groups: return "/groups"
            case .group(let id): return "/groups/\(id)"
            case .groupMembers(let groupId): return "/groups/\(groupId)/members"
            case .listExpenses(let groupId): return "/groups/\(groupId)/expenses"
            case .createExpense(let groupId): return "/groups/\(groupId)/expenses"
            case .listDebts(let groupId): return "/groups/\(groupId)/debts"
            case .createDebt(let groupId): return "/groups/\(groupId)/debts"
            case .debtDetails(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .contribute(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/contributions"
            case .finalizeFunding(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/finalize"
            case .repay(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/repayments"
            case .listBundles(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .createBundle(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .bundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)"
            }
        }
        
        var url: URL? {
            return URL(string: APIEndpoints.baseURL + self.string)
        }
    }
}
