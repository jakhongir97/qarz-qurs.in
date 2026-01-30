
import Foundation

struct APIEndpoints {
    static let baseURL = "https://qarz-qurs.uz/api" // Production
    
    enum Path {
        case requestOTP
        case verifyOTP
        case logout
        case me
        case updateName
        case deleteAccount
        case users
        case enums
        case contacts
        case syncContacts
        case inviteContact
        case acceptInvite
        case groups
        case group(id: Int)
        case groupMembers(groupId: Int)
        case addGroupMembers(groupId: Int)
        case leaveGroup(groupId: Int)
        case listExpenses(groupId: Int)
        case createExpense(groupId: Int)
        case expense(groupId: Int, expenseId: Int)
        case finalizeExpense(groupId: Int, expenseId: Int)
        case addExpensePayment(groupId: Int, expenseId: Int)
        case listDebts(groupId: Int)
        case createDebt(groupId: Int)
        case debtDetails(groupId: Int, debtId: Int)
        case contribute(groupId: Int, debtId: Int)
        case finalizeFunding(groupId: Int, debtId: Int)
        case repay(groupId: Int, debtId: Int)
        case listBundles(groupId: Int)
        case createBundle(groupId: Int)
        case bundle(groupId: Int, bundleId: Int)
        case obligations
        
        var string: String {
            switch self {
            case .requestOTP: return "/auth/request-otp"
            case .verifyOTP: return "/auth/verify-otp"
            case .logout: return "/logout"
            case .me: return "/me"
            case .updateName: return "/me/name"
            case .deleteAccount: return "/me"
            case .users: return "/users"
            case .enums: return "/enums"
            case .contacts: return "/contacts"
            case .syncContacts: return "/contacts/sync"
            case .inviteContact: return "/contacts/invite"
            case .acceptInvite: return "/invites/accept"
            case .groups: return "/groups"
            case .group(let id): return "/groups/\(id)"
            case .groupMembers(let groupId): return "/groups/\(groupId)/members"
            case .addGroupMembers(let groupId): return "/groups/\(groupId)/members"
            case .leaveGroup(let groupId): return "/groups/\(groupId)/leave"
            case .listExpenses(let groupId): return "/groups/\(groupId)/expenses"
            case .createExpense(let groupId): return "/groups/\(groupId)/expenses"
            case .expense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)"
            case .finalizeExpense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/finalize"
            case .addExpensePayment(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/payments"
            case .listDebts(let groupId): return "/groups/\(groupId)/debts"
            case .createDebt(let groupId): return "/groups/\(groupId)/debts"
            case .debtDetails(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .contribute(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/contributions"
            case .finalizeFunding(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/finalize"
            case .repay(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/repayments"
            case .listBundles(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .createBundle(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .bundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)"
            case .obligations: return "/obligations"
            }
        }
        
        var url: URL? {
            return URL(string: APIEndpoints.baseURL + self.string)
        }
    }
}
