
import Foundation

enum BalanceType: String, Codable, Hashable, CaseIterable {
    case pay
    case receive
}

enum ActivityExportContextType: String, Codable, Hashable, CaseIterable {
    case pair
    case group
    case bundle
}

struct APIEndpoints {
    private static let productionBaseURL = "https://qarz-qurs.uz/api"

    static var allowsInsecureNetworking: Bool {
#if DEBUG
        true
#else
        false
#endif
    }

    static var allowsLoopbackNetworking: Bool {
#if targetEnvironment(simulator)
        true
#else
        false
#endif
    }

    static var baseURL: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
           let normalized = validatedBaseURL(
               configured,
               allowInsecureNetworking: allowsInsecureNetworking
           ) {
            return normalized
        }
        return productionBaseURL
    }

    static var isProduction: Bool {
        guard let host = URL(string: baseURL)?.host?.lowercased() else { return false }
        return host == "qarz-qurs.uz" || host.hasSuffix(".qarz-qurs.uz")
    }

    static var useLegacyApplePayIntentEndpoint: Bool {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "USE_LEGACY_APPLE_PAY_INTENT_ENDPOINT") else {
            return false
        }
        if let boolValue = raw as? Bool {
            return boolValue
        }
        if let stringValue = raw as? String {
            return NSString(string: stringValue).boolValue
        }
        if let numberValue = raw as? NSNumber {
            return numberValue.boolValue
        }
        return false
    }

    static func validatedBaseURL(
        _ value: String,
        allowInsecureNetworking: Bool,
        allowLoopbackNetworking: Bool = allowsLoopbackNetworking
    ) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed

        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host?.lowercased() else {
            return nil
        }

        if isLoopbackOnlyHost(host) && !allowLoopbackNetworking {
            return nil
        }

        if !allowInsecureNetworking {
            guard scheme == "https" else { return nil }
            guard !isInsecureHostForProduction(host) else { return nil }
        }

        return normalized
    }

    static func isInsecureHostForProduction(_ rawHost: String) -> Bool {
        let host = rawHost
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !host.isEmpty else { return true }

        if isLoopbackOnlyHost(host) || host.hasSuffix(".local") {
            return true
        }

        return false
    }

    static func isLoopbackOnlyHost(_ rawHost: String) -> Bool {
        let host = rawHost
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !host.isEmpty else { return true }

        if host == "localhost" || host == "::1" || host == "0.0.0.0" {
            return true
        }

        return host.hasPrefix("127.")
    }

    private static func normalizedEndpointPath(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var normalized = trimmed
        if !normalized.hasPrefix("/") {
            normalized = "/" + normalized
        }
        if normalized.count > 1, normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return normalized
    }
    
    enum Path {
        case requestOTP
        case verifyOTP
        case enums
        case systemDBReset
        case logout
        case me
        case meBalances(
            type: BalanceType,
            sourceType: ObligationSourceType? = nil,
            sourceId: Int? = nil,
            page: Int? = nil,
            perPage: Int? = nil
        )
        case updateName
        case deleteAccount
        case users
        case contacts
        case syncContacts
        case inviteContact
        case registerDevice
        case unregisterDevice
        case acceptInvite
        case groups(page: Int? = nil, perPage: Int? = nil)
        case group(id: Int)
        case groupMembers(groupId: Int)
        case addGroupMembers(groupId: Int)
        case leaveGroup(groupId: Int)
        case archiveGroup(groupId: Int)
        case listExpenses(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createExpense(groupId: Int)
        case expense(groupId: Int, expenseId: Int)
        case finalizeExpense(groupId: Int, expenseId: Int)
        case closeExpense(groupId: Int, expenseId: Int)
        case listDebts(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createDebt(groupId: Int)
        case debtDetails(groupId: Int, debtId: Int)
        case finalizeDebt(groupId: Int, debtId: Int)
        case cancelDebt(groupId: Int, debtId: Int)
        case listBundles(groupId: Int, page: Int? = nil, perPage: Int? = nil)
        case createBundle(groupId: Int)
        case bundle(groupId: Int, bundleId: Int)
        case finalizeBundle(groupId: Int, bundleId: Int)
        case bundleItems(groupId: Int, bundleId: Int)
        case bundleObligations(groupId: Int, bundleId: Int)
        case groupPayPreview(groupId: Int)
        case groupPayExecute(groupId: Int)
        case pairs(page: Int? = nil, perPage: Int? = nil)
        case pair(id: Int)
        case pairWith(userId: Int)
        case pairDue(pairId: Int)
        case listPairExpenses(pairId: Int, page: Int? = nil, perPage: Int? = nil)
        case createPairExpense(pairId: Int)
        case pairExpense(pairId: Int, expenseId: Int)
        case finalizePairExpense(pairId: Int, expenseId: Int)
        case closePairExpense(pairId: Int, expenseId: Int)
        case listPairDebts(pairId: Int, page: Int? = nil, perPage: Int? = nil)
        case createPairDebt(pairId: Int)
        case pairDebt(pairId: Int, debtId: Int)
        case finalizePairDebt(pairId: Int, debtId: Int)
        case cancelPairDebt(pairId: Int, debtId: Int)
        case pairPayPreview(pairId: Int)
        case pairPayExecute(pairId: Int)
        case activityExportCSV(
            contextType: ActivityExportContextType? = nil,
            contextId: Int? = nil,
            dateFrom: String? = nil,
            dateTo: String? = nil
        )
        case activityExportPDF(
            contextType: ActivityExportContextType? = nil,
            contextId: Int? = nil,
            dateFrom: String? = nil,
            dateTo: String? = nil
        )
        case unifiedPayPreview
        case unifiedPayExecute
        case createPaymentIntent
        case paymentIntent(paymentId: String)
        case createApplePayIntent
        case applePayIntent(paymentId: String)
        
        var string: String {
            switch self {
            case .requestOTP: return "/auth/request-otp"
            case .verifyOTP: return "/auth/verify-otp"
            case .enums: return "/enums"
            case .systemDBReset: return "/system/db-reset"
            case .logout: return "/logout"
            case .me: return "/me"
            case .meBalances: return "/me/balances"
            case .updateName: return "/me/name"
            case .deleteAccount: return "/me"
            case .users: return "/users"
            case .contacts: return "/contacts"
            case .syncContacts: return "/contacts/sync"
            case .inviteContact: return "/contacts/invite"
            case .registerDevice: return "/me/devices/register"
            case .unregisterDevice: return "/me/devices/unregister"
            case .acceptInvite: return "/invites/accept"
            case .groups(_, _): return "/groups"
            case .group(let id): return "/groups/\(id)"
            case .groupMembers(let groupId): return "/groups/\(groupId)/members"
            case .addGroupMembers(let groupId): return "/groups/\(groupId)/members"
            case .leaveGroup(let groupId): return "/groups/\(groupId)/leave"
            case .archiveGroup(let groupId): return "/groups/\(groupId)/archive"
            case .listExpenses(let groupId, _, _): return "/groups/\(groupId)/expenses"
            case .createExpense(let groupId): return "/groups/\(groupId)/expenses"
            case .expense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)"
            case .finalizeExpense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/finalize"
            case .closeExpense(let groupId, let expenseId): return "/groups/\(groupId)/expenses/\(expenseId)/close"
            case .listDebts(let groupId, _, _): return "/groups/\(groupId)/debts"
            case .createDebt(let groupId): return "/groups/\(groupId)/debts"
            case .debtDetails(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .finalizeDebt(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)/finalize"
            case .cancelDebt(let groupId, let debtId): return "/groups/\(groupId)/debts/\(debtId)"
            case .listBundles(let groupId, _, _): return "/groups/\(groupId)/expense-bundles"
            case .createBundle(let groupId): return "/groups/\(groupId)/expense-bundles"
            case .bundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)"
            case .finalizeBundle(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/finalize"
            case .bundleItems(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/items"
            case .bundleObligations(let groupId, let bundleId): return "/groups/\(groupId)/expense-bundles/\(bundleId)/obligations"
            case .groupPayPreview(let groupId): return "/groups/\(groupId)/pay/preview"
            case .groupPayExecute(let groupId): return "/groups/\(groupId)/pay"
            case .pairs(_, _): return "/pairs"
            case .pair(let id): return "/pairs/\(id)"
            case .pairWith(let userId): return "/pairs/with/\(userId)"
            case .pairDue(let pairId): return "/pairs/\(pairId)/due"
            case .listPairExpenses(let pairId, _, _): return "/pairs/\(pairId)/expenses"
            case .createPairExpense(let pairId): return "/pairs/\(pairId)/expenses"
            case .pairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)"
            case .finalizePairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/finalize"
            case .closePairExpense(let pairId, let expenseId): return "/pairs/\(pairId)/expenses/\(expenseId)/close"
            case .listPairDebts(let pairId, _, _): return "/pairs/\(pairId)/debts"
            case .createPairDebt(let pairId): return "/pairs/\(pairId)/debts"
            case .pairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)"
            case .finalizePairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)/finalize"
            case .cancelPairDebt(let pairId, let debtId): return "/pairs/\(pairId)/debts/\(debtId)"
            case .pairPayPreview(let pairId): return "/pairs/\(pairId)/pay/preview"
            case .pairPayExecute(let pairId): return "/pairs/\(pairId)/pay"
            case .activityExportCSV: return "/activity/export.csv"
            case .activityExportPDF: return "/activity/export.pdf"
            case .unifiedPayPreview: return "/pay/preview"
            case .unifiedPayExecute: return "/pay"
            case .createPaymentIntent: return "/payments/intents"
            case .paymentIntent(let paymentId): return "/payments/intents/\(paymentId)"
            case .createApplePayIntent: return "/apple-pay/intents"
            case .applePayIntent(let paymentId): return "/apple-pay/intents/\(paymentId)"
            }
        }

        private var queryItems: [URLQueryItem] {
            func paginationQueryItems(page: Int?, perPage: Int?) -> [URLQueryItem] {
                var items: [URLQueryItem] = []
                if let page, page > 0 {
                    items.append(URLQueryItem(name: "page", value: "\(page)"))
                }
                if let perPage, perPage > 0 {
                    items.append(URLQueryItem(name: "per_page", value: "\(perPage)"))
                }
                return items
            }

            switch self {
            case .meBalances(let type, let sourceType, let sourceId, let page, let perPage):
                var items = [URLQueryItem(name: "type", value: type.rawValue)]
                if let sourceType {
                    items.append(URLQueryItem(name: "source_type", value: "\(sourceType.rawValue)"))
                }
                if let sourceId {
                    items.append(URLQueryItem(name: "source_id", value: "\(sourceId)"))
                }
                if let page, page > 0 {
                    items.append(URLQueryItem(name: "page", value: "\(page)"))
                }
                if let perPage, perPage > 0 {
                    items.append(URLQueryItem(name: "per_page", value: "\(perPage)"))
                }
                return items
            case .groups(let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listExpenses(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listDebts(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listBundles(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .pairs(let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listPairExpenses(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .listPairDebts(_, let page, let perPage):
                return paginationQueryItems(page: page, perPage: perPage)
            case .activityExportCSV(let contextType, let contextId, let dateFrom, let dateTo),
                 .activityExportPDF(let contextType, let contextId, let dateFrom, let dateTo):
                var items: [URLQueryItem] = []
                if let contextType {
                    items.append(URLQueryItem(name: "context_type", value: contextType.rawValue))
                }
                if let contextId {
                    items.append(URLQueryItem(name: "context_id", value: "\(contextId)"))
                }
                if let dateFrom,
                   !dateFrom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    items.append(URLQueryItem(name: "date_from", value: dateFrom))
                }
                if let dateTo,
                   !dateTo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    items.append(URLQueryItem(name: "date_to", value: dateTo))
                }
                return items
            default:
                return []
            }
        }
        
        var url: URL? {
            guard var components = URLComponents(string: APIEndpoints.baseURL + self.string) else {
                return nil
            }
            if !queryItems.isEmpty {
                components.queryItems = queryItems
            }
            return components.url
        }
    }
}
