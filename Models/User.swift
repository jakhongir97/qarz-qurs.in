
import Foundation

// MARK: - Auth

struct OTPRequest: Codable, Hashable {
    let phone: String
}

struct OTPRequestPayload: Codable, Hashable {
    let phone: String
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case expiresAt = "expires_at"
    }
}

struct OTPVerificationRequest: Codable, Hashable {
    let phone: String
    let code: String
}

struct OTPVerificationPayload: Codable, Hashable {
    let phone: String
    let phoneConfirmed: Bool
    let phoneConfirmationToken: String
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case phoneConfirmed = "phone_confirmed"
        case phoneConfirmationToken = "phone_confirmation_token"
        case expiresAt = "expires_at"
    }
}

struct AcceptedLegalDocumentRequest: Codable, Hashable {
    let code: String
    let version: String
    let contentHash: String

    enum CodingKeys: String, CodingKey {
        case code, version
        case contentHash = "content_hash"
    }
}

struct LegalAcceptanceRequest: Codable, Hashable {
    let acceptedLegalDocuments: [AcceptedLegalDocumentRequest]

    enum CodingKeys: String, CodingKey {
        case acceptedLegalDocuments = "accepted_legal_documents"
    }
}

struct LegalRequiredPayload: Codable, Hashable {
    let context: String
    let acceptanceRequired: Bool
    let requiredDocuments: [LegalDocument]

    enum CodingKeys: String, CodingKey {
        case context
        case acceptanceRequired = "acceptance_required"
        case requiredDocuments = "required_documents"
    }
}

struct LegalDocument: Codable, Identifiable, Hashable {
    let code: String
    let type: String?
    let version: String
    let title: String
    let acceptanceText: String?
    let summary: [String]?
    let bodyFormat: String?
    let body: String?
    let contentHash: String
    let requiresReacceptance: Bool?
    let effectiveAt: String?
    let publishedAt: String?

    var id: String { "\(code)-\(version)-\(contentHash)" }

    enum CodingKeys: String, CodingKey {
        case code, type, version, title, summary, body
        case acceptanceText = "acceptance_text"
        case bodyFormat = "body_format"
        case contentHash = "content_hash"
        case requiresReacceptance = "requires_reacceptance"
        case effectiveAt = "effective_at"
        case publishedAt = "published_at"
    }

    var acceptedRequest: AcceptedLegalDocumentRequest {
        AcceptedLegalDocumentRequest(code: code, version: version, contentHash: contentHash)
    }
}

struct AcceptedLegalDocument: Codable, Hashable {
    let code: String
    let version: String
    let title: String?
    let contentHash: String
    let acceptedAt: String?
    let context: String?

    enum CodingKeys: String, CodingKey {
        case code, version, title, context
        case contentHash = "content_hash"
        case acceptedAt = "accepted_at"
    }
}

struct LegalAcceptanceSnapshot: Codable, Hashable {
    let acceptedDocuments: [AcceptedLegalDocument]

    enum CodingKeys: String, CodingKey {
        case acceptedDocuments = "accepted_documents"
    }
}

struct MyIDSessionRequest: Codable, Hashable {
    let acceptedLegalDocuments: [AcceptedLegalDocumentRequest]
    let phoneNumber: String?
    let phoneConfirmationToken: String?
    let birthDate: String?
    let deviceId: String?
    let appVersion: String?
    let locale: String?
    let isResident: Bool?
    let passData: String?
    let threshold: Double?

    enum CodingKeys: String, CodingKey {
        case locale, threshold
        case acceptedLegalDocuments = "accepted_legal_documents"
        case phoneNumber = "phone_number"
        case phoneConfirmationToken = "phone_confirmation_token"
        case birthDate = "birth_date"
        case deviceId = "device_id"
        case appVersion = "app_version"
        case isResident = "is_resident"
        case passData = "pass_data"
    }

    init(
        acceptedLegalDocuments: [AcceptedLegalDocumentRequest],
        phoneNumber: String? = nil,
        phoneConfirmationToken: String? = nil,
        birthDate: String? = nil,
        deviceId: String? = nil,
        appVersion: String? = nil,
        locale: String? = nil,
        isResident: Bool? = nil,
        passData: String? = nil,
        threshold: Double? = nil
    ) {
        self.acceptedLegalDocuments = acceptedLegalDocuments
        self.phoneNumber = phoneNumber
        self.phoneConfirmationToken = phoneConfirmationToken
        self.birthDate = birthDate
        self.deviceId = deviceId
        self.appVersion = appVersion
        self.locale = locale
        self.isResident = isResident
        self.passData = passData
        self.threshold = threshold
    }
}

struct MyIDSessionPayload: Codable, Hashable {
    let correlationId: String?
    let verificationId: String
    let provider: String?
    let status: Int?
    let requestedAt: String?
    let legal: LegalAcceptanceSnapshot?
    let sdk: MyIDSDKSession

    enum CodingKeys: String, CodingKey {
        case provider, status, legal, sdk
        case correlationId = "correlation_id"
        case verificationId = "verification_id"
        case requestedAt = "requested_at"
    }
}

struct MyIDSDKSession: Codable, Hashable {
    let provider: String?
    let sessionId: String
    let clientHash: String?
    let clientHashId: String?
    let environment: String?
    let flow: String?
    let expiresInSeconds: Int?

    enum CodingKeys: String, CodingKey {
        case provider, flow, environment
        case sessionId = "session_id"
        case clientHash = "client_hash"
        case clientHashId = "client_hash_id"
        case expiresInSeconds = "expires_in_seconds"
    }
}

enum MyIDSDKEnvironmentPolicy {
    enum Environment: Equatable {
        case debug
        case production
    }

    static func resolved(_ rawValue: String?) -> Environment? {
        switch rawValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "debug", "dev", "sandbox", "test", "testing": .debug
        case "production", "prod": .production
        default: nil
        }
    }

    static func isProduction(_ rawValue: String?) -> Bool {
        resolved(rawValue) == .production
    }
}

enum MyIDSDKLaunchFailure: String, Equatable {
    case missingSessionId = "missing_session_id"
    case missingClientHash = "missing_client_hash"
    case missingClientHashId = "missing_client_hash_id"
    case unsupportedEnvironment = "unsupported_environment"

    var messageKey: String {
        switch self {
        case .missingSessionId:
            "auth_myid_session_missing"
        case .missingClientHash, .missingClientHashId:
            "auth_myid_configuration_missing"
        case .unsupportedEnvironment:
            "auth_myid_environment_invalid"
        }
    }
}

enum MyIDSDKSessionPolicy {
    static func launchFailure(for session: MyIDSDKSession) -> MyIDSDKLaunchFailure? {
        guard normalized(session.sessionId) != nil else { return .missingSessionId }
        guard normalized(session.clientHash) != nil else { return .missingClientHash }
        guard normalized(session.clientHashId) != nil else { return .missingClientHashId }
        guard MyIDSDKEnvironmentPolicy.resolved(session.environment) != nil else {
            return .unsupportedEnvironment
        }
        return nil
    }

    static func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
    }
}

struct MyIDCompleteRequest: Codable, Hashable {
    let code: String
}

struct MyIDCompletionResponse: Codable, Hashable {
    let token: String
    let user: User
    let verification: MyIDVerificationSnapshot?
}

struct MyIDVerificationSnapshot: Codable, Hashable {
    let id: String?
    let provider: String?
    let status: Int?
    let resultCode: String?
    let comparisonValue: String?
    let completedAt: String?
    let consentAt: String?
    let legal: LegalAcceptanceSnapshot?

    enum CodingKeys: String, CodingKey {
        case id, provider, status, legal
        case resultCode = "result_code"
        case comparisonValue = "comparison_value"
        case completedAt = "completed_at"
        case consentAt = "consent_at"
    }
}

// MARK: - User

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let phone: String?
    let firstName: String?
    let lastName: String?
    let middleName: String?
    let role: String?
    let status: UserStatus?
    let identification: UserIdentificationSnapshot?
    let legal: UserLegalSnapshot?
    let currentPay: Int?
    let currentReceive: Int?
    let currentPayByCurrency: [String: Int]?
    let currentReceiveByCurrency: [String: Int]?
    let overallByViewCurrency: [String: Int]?
    let selectedCurrencyCode: String?
    
    enum CodingKeys: String, CodingKey {
        case id, phone, role, status
        case firstName = "first_name"
        case lastName = "last_name"
        case middleName = "middle_name"
        case identification
        case identificationStatus = "identification_status"
        case requiresIdentification = "requires_identification"
        case legal
        case currentPay = "current_pay"
        case currentReceive = "current_receive"
        case currentPayByCurrency = "current_pay_by_currency"
        case currentReceiveByCurrency = "current_receive_by_currency"
        case overallByViewCurrency = "overall_by_view_currency"
        case totalsByCurrency = "totals_by_currency"
        case balance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        middleName = try container.decodeIfPresent(String.self, forKey: .middleName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        status = try container.decodeIfPresent(UserStatus.self, forKey: .status)
        if let nestedIdentification = try container.decodeIfPresent(UserIdentificationSnapshot.self, forKey: .identification) {
            identification = nestedIdentification
        } else if let flatStatus = try? container.decodeIfPresent(Int.self, forKey: .identificationStatus) {
            // The MyID-completion endpoint returns identification as a flat top-level
            // `identification_status` (+ optional `requires_identification`) rather than the
            // nested object /me uses. Reconstruct a snapshot so callers reading
            // `user.identification` off that response don't see a just-verified user as nil.
            let requires = try? container.decodeIfPresent(Bool.self, forKey: .requiresIdentification)
            identification = UserIdentificationSnapshot(
                status: flatStatus,
                provider: nil,
                pinfl: nil,
                dateOfBirth: nil,
                gender: nil,
                identifiedAt: nil,
                requiresIdentification: requires ?? nil
            )
        } else {
            identification = nil
        }
        legal = try container.decodeIfPresent(UserLegalSnapshot.self, forKey: .legal)
        let balanceSnapshot = try container.decodeIfPresent(BalanceSnapshot.self, forKey: .balance)

        let directCurrentPay = try container.decodeMinorUnitsIfPresent(forKey: .currentPay)
        let directCurrentReceive = try container.decodeMinorUnitsIfPresent(forKey: .currentReceive)
        let directCurrentPayByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentPayByCurrency
        )
        let directCurrentReceiveByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentReceiveByCurrency
        )
        let directOverallByViewCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .overallByViewCurrency
        )
        let overallByTotalsByCurrency = Self.decodeOverallByTotalsByCurrencyIfPresent(
            container: container,
            key: .totalsByCurrency
        )

        let selectedTotalsEntry = balanceSnapshot?.selectedTotalsByViewCurrencyEntry
        let nonMixedByCurrency = balanceSnapshot?.balancesByCurrencyMaps

        currentPay = directCurrentPay ?? selectedTotalsEntry?.pay
        currentReceive = directCurrentReceive ?? selectedTotalsEntry?.receive
        currentPayByCurrency = directCurrentPayByCurrency ?? nonMixedByCurrency?.payByCurrency
        currentReceiveByCurrency = directCurrentReceiveByCurrency ?? nonMixedByCurrency?.receiveByCurrency
        overallByViewCurrency = directOverallByViewCurrency
            ?? balanceSnapshot?.overallByViewCurrency
            ?? overallByTotalsByCurrency
        selectedCurrencyCode = balanceSnapshot?.selectedCurrencyCode
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encodeIfPresent(middleName, forKey: .middleName)
        try container.encodeIfPresent(role, forKey: .role)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(identification, forKey: .identification)
        try container.encodeIfPresent(legal, forKey: .legal)
        try container.encodeMinorUnitsIfPresent(currentPay, forKey: .currentPay)
        try container.encodeMinorUnitsIfPresent(currentReceive, forKey: .currentReceive)
        try container.encodeIfPresent(currentPayByCurrency, forKey: .currentPayByCurrency)
        try container.encodeIfPresent(currentReceiveByCurrency, forKey: .currentReceiveByCurrency)
        try container.encodeIfPresent(overallByViewCurrency, forKey: .overallByViewCurrency)
    }

    private static func decodeOverallByTotalsByCurrencyIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        guard let totalsByCurrency = try? container.decode([String: TotalsByCurrencyEntry].self, forKey: key),
              !totalsByCurrency.isEmpty else {
            return nil
        }

        var overall: [String: Int] = [:]
        for (rawCode, entry) in totalsByCurrency {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            let net = entry.receive - entry.pay
            if net != 0 {
                overall[code] = net
            }
        }
        return overall.isEmpty ? nil : overall
    }

    private struct TotalsByCurrencyEntry: Decodable {
        let pay: Int
        let receive: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
        }
    }
    
    var fullName: String {
        [firstName, lastName].compactMap { $0 }.joined(separator: " ")
    }
    
    // For manual init if needed
    init(
        id: Int,
        phone: String?,
        firstName: String?,
        lastName: String?,
        middleName: String? = nil,
        role: String?,
        status: UserStatus?,
        identification: UserIdentificationSnapshot? = nil,
        legal: UserLegalSnapshot? = nil,
        currentPay: Int? = nil,
        currentReceive: Int? = nil,
        currentPayByCurrency: [String: Int]? = nil,
        currentReceiveByCurrency: [String: Int]? = nil,
        overallByViewCurrency: [String: Int]? = nil,
        selectedCurrencyCode: String? = nil
    ) {
        self.id = id
        self.phone = phone
        self.firstName = firstName
        self.lastName = lastName
        self.middleName = middleName
        self.role = role
        self.status = status
        self.identification = identification
        self.legal = legal
        self.currentPay = currentPay
        self.currentReceive = currentReceive
        self.currentPayByCurrency = currentPayByCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.currentReceiveByCurrency = currentReceiveByCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.overallByViewCurrency = overallByViewCurrency.flatMap(CurrencyMinorUnitsSupport.normalized(from:))
        self.selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(selectedCurrencyCode)
    }

    private struct BalanceSnapshot: Decodable {
        let selectedCurrencyCode: String?
        let totalsByViewCurrency: [String: ViewTotals]
        let balancesByCurrency: [BalanceByCurrencyRow]

        enum CodingKeys: String, CodingKey {
            case selectedCurrencyCode = "selected_currency_code"
            case totalsByViewCurrency = "totals_by_view_currency"
            case balancesByCurrency = "balances_by_currency"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let raw = try container.decodeIfPresent(String.self, forKey: .selectedCurrencyCode) {
                selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(raw)
            } else {
                selectedCurrencyCode = nil
            }

            totalsByViewCurrency = Self.decodeTotalsByViewCurrency(from: container, key: .totalsByViewCurrency)
            balancesByCurrency = Self.decodeBalancesByCurrency(from: container, key: .balancesByCurrency)
        }

        var selectedTotalsByViewCurrencyEntry: ViewTotals? {
            if let selectedCurrencyCode,
               let selected = totalsByViewCurrency[selectedCurrencyCode] {
                return selected
            }
            if let uzs = totalsByViewCurrency["UZS"] {
                return uzs
            }
            return totalsByViewCurrency
                .sorted { lhs, rhs in lhs.key < rhs.key }
                .first?
                .value
        }

        var overallByViewCurrency: [String: Int]? {
            var result: [String: Int] = [:]
            for (code, totals) in totalsByViewCurrency {
                if totals.balance != 0 {
                    result[code] = totals.balance
                }
            }
            return result.isEmpty ? nil : result
        }

        var balancesByCurrencyMaps: (payByCurrency: [String: Int], receiveByCurrency: [String: Int])? {
            var payByCurrency: [String: Int] = [:]
            var receiveByCurrency: [String: Int] = [:]

            for row in balancesByCurrency {
                guard let code = row.currencyCode else { continue }
                payByCurrency[code] = row.pay
                receiveByCurrency[code] = row.receive
            }

            if payByCurrency.isEmpty && receiveByCurrency.isEmpty {
                return nil
            }

            return (payByCurrency, receiveByCurrency)
        }

        private static func decodeTotalsByViewCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [String: ViewTotals] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return [:]
            }

            guard let rawMap = try? container.decode([String: ViewTotals].self, forKey: key) else {
                return [:]
            }

            var normalized: [String: ViewTotals] = [:]
            for (rawCode, totals) in rawMap {
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
                normalized[code] = totals
            }
            return normalized
        }

        private static func decodeBalancesByCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [BalanceByCurrencyRow] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return []
            }

            if let rows = try? container.decode([BalanceByCurrencyRow].self, forKey: key) {
                return rows
            }

            if let map = try? container.decode([String: ViewTotals].self, forKey: key) {
                return map.compactMap { rawCode, totals in
                    guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { return nil }
                    return BalanceByCurrencyRow(currencyCode: code, pay: totals.pay, receive: totals.receive, balance: totals.balance)
                }
            }

            return []
        }
    }

    private struct ViewTotals: Decodable {
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }
    }

    private struct BalanceByCurrencyRow: Decodable {
        let currencyCode: String?
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case currencyCode = "currency_code"
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let rawCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) {
                currencyCode = MoneyCodec.normalizedCurrencyCode(rawCode)
            } else {
                currencyCode = nil
            }
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }

        init(currencyCode: String, pay: Int, receive: Int, balance: Int) {
            self.currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode)
            self.pay = pay
            self.receive = receive
            self.balance = balance
        }
    }
}

struct UserListResponse: Codable {
    let data: [User]
    let total: Int
}

struct UserIdentificationSnapshot: Codable, Hashable {
    let status: Int?
    let provider: String?
    let pinfl: String?
    let dateOfBirth: String?
    let gender: String?
    let identifiedAt: String?
    let requiresIdentification: Bool?

    enum CodingKeys: String, CodingKey {
        case status, provider, pinfl, gender
        case dateOfBirth = "date_of_birth"
        case identifiedAt = "identified_at"
        case requiresIdentification = "requires_identification"
    }
}

struct UserLegalSnapshot: Codable, Hashable {
    let acceptanceRequired: Bool?
    let requiredDocuments: [LegalDocument]?

    enum CodingKeys: String, CodingKey {
        case acceptanceRequired = "acceptance_required"
        case requiredDocuments = "required_documents"
    }
}
