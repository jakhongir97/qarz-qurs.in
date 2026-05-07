import Foundation

struct PayTargetOption: Identifiable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int
    let title: String
    let subtitle: String?
    let remainingAmount: Int
    let createdAt: String?

    var id: String { "\(sourceType.rawValue)-\(sourceId)" }

    var target: PayTarget {
        PayTarget(sourceType: sourceType, sourceId: sourceId)
    }
}

struct PayOperationInput: Hashable {
    let scope: ScopeContext
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let settlementStrategy: SettlementStrategy

    var scopeType: PayScopeType {
        PayScopeType(scope: scope)
    }

    var scopeId: Int {
        scope.id
    }

    func makePreviewRequest() -> UnifiedPayPreviewRequest {
        UnifiedPayPreviewRequest(
            scopeType: scopeType,
            scopeId: scopeId,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy
        )
    }

    func makeExecuteRequest(
        paymentChannel: PaymentChannel,
        idempotencyKey: String
    ) -> UnifiedPayExecuteRequest {
        UnifiedPayExecuteRequest(
            scopeType: scopeType,
            scopeId: scopeId,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy,
            paymentChannel: paymentChannel,
            idempotencyKey: idempotencyKey
        )
    }

    func makePaymentIntentRequest(method: ExternalPaymentMethod) -> PaymentIntentRequest? {
        guard let amount else { return nil }
        return PaymentIntentRequest(
            method: method,
            scopeType: scopeType,
            scopeId: scopeId,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy
        )
    }

    func makeLegacyApplePayIntentRequest() -> ApplePayIntentRequest? {
        guard let amount else { return nil }
        return ApplePayIntentRequest(
            scopeType: scopeType,
            scopeId: scopeId,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            settlementStrategy: settlementStrategy
        )
    }
}

struct ExecuteRequestFingerprint: Hashable {
    let scope: ScopeContext
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let settlementStrategy: SettlementStrategy
    let paymentChannel: PaymentChannel
}

extension ExecuteRequestFingerprint {
    init(input: PayOperationInput, paymentChannel: PaymentChannel) {
        self.init(
            scope: input.scope,
            amount: input.amount,
            mode: input.mode,
            target: input.target,
            payCurrencyCode: input.payCurrencyCode,
            sourceCurrencyCode: input.sourceCurrencyCode,
            settlementStrategy: input.settlementStrategy,
            paymentChannel: paymentChannel
        )
    }
}

struct ExecuteIdempotencyStore {
    private var pendingRequestFingerprint: ExecuteRequestFingerprint?
    private var pendingIdempotencyKey: String?

    mutating func resolve(for fingerprint: ExecuteRequestFingerprint) -> String {
        if pendingRequestFingerprint == fingerprint,
           let existing = pendingIdempotencyKey {
            return existing
        }

        let generated = UUID().uuidString
        pendingRequestFingerprint = fingerprint
        pendingIdempotencyKey = generated
        return generated
    }

    mutating func clear() {
        pendingRequestFingerprint = nil
        pendingIdempotencyKey = nil
    }
}

enum PayAnalyticsSupport {
    static func previewSuccessProperties(
        input: PayOperationInput,
        preview: PayPreviewResult
    ) -> [String: String] {
        properties(
            base: [
                "mode": input.mode.rawValue,
                "allocations": "\(preview.allocations.count)",
                "settlement_strategy": input.settlementStrategy.rawValue
            ],
            fxRate: preview.fxRate
        )
    }

    static func previewFailureProperties(input: PayOperationInput) -> [String: String] {
        properties(
            base: [
                "mode": input.mode.rawValue,
                "settlement_strategy": input.settlementStrategy.rawValue
            ],
            fxRate: nil
        )
    }

    static func executionProperties(
        input: PayOperationInput,
        paymentChannel: PaymentChannel,
        fxRate: String?
    ) -> [String: String] {
        properties(
            base: [
                "mode": input.mode.rawValue,
                "settlement_strategy": input.settlementStrategy.rawValue,
                "payment_channel": paymentChannel.rawValue
            ],
            fxRate: fxRate
        )
    }

    static func externalIntentProperties(
        method: ExternalPaymentMethod,
        settlementStrategy: SettlementStrategy,
        fxRate: String?
    ) -> [String: String] {
        properties(
            base: [
                "method": method.rawValue,
                "settlement_strategy": settlementStrategy.rawValue
            ],
            fxRate: fxRate
        )
    }

    private static func properties(
        base: [String: String],
        fxRate: String?
    ) -> [String: String] {
        let normalizedRate = fxRate?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty

        var properties = base
        properties["fx_locked"] = normalizedRate == nil ? "false" : "true"
        properties["fx_provider"] = "unknown"

        if let normalizedRate {
            properties["fx_rate"] = normalizedRate
        }

        return properties
    }
}

enum PayTargetOptionsSupport {
    static func build(from items: [MeBalanceItem], scope: ScopeContext) -> [PayTargetOption] {
        var deduplicated: [String: PayTargetOption] = [:]

        for item in items {
            guard matchesCurrentScope(item, scope: scope) else { continue }
            guard let sourceType = item.sourceType, let sourceId = item.sourceId else { continue }

            let remainingAmount = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
            guard remainingAmount > 0 else { continue }

            let fallbackTitle: String
            switch sourceType {
            case .debt:
                fallbackTitle = String(format: "format_debt_id".localized, sourceId)
            case .expense:
                fallbackTitle = String(format: "format_expense_id".localized, sourceId)
            case .expenseBundle:
                fallbackTitle = String(format: "format_bundle_id".localized, sourceId)
            case .consolidation:
                fallbackTitle = "Consolidation #\(sourceId)"
            }

            let title = nonEmpty(item.title)
                ?? nonEmpty(item.sourceTitle)
                ?? fallbackTitle

            let subtitle = nonEmpty(item.counterpartyFullName)
                ?? nonEmpty(item.scopeTitle)
                ?? item.scopeType?.title

            let option = PayTargetOption(
                sourceType: sourceType,
                sourceId: sourceId,
                title: title,
                subtitle: subtitle,
                remainingAmount: remainingAmount,
                createdAt: item.createdAt
            )

            let key = option.id
            if let existing = deduplicated[key] {
                if option.remainingAmount > existing.remainingAmount {
                    deduplicated[key] = option
                }
            } else {
                deduplicated[key] = option
            }
        }

        return deduplicated.values.sorted { lhs, rhs in
            let leftDate = DateParser.parse(lhs.createdAt)
            let rightDate = DateParser.parse(rhs.createdAt)
            switch (leftDate, rightDate) {
            case let (.some(left), .some(right)):
                if left != right { return left > right }
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                break
            }

            if lhs.remainingAmount != rhs.remainingAmount {
                return lhs.remainingAmount > rhs.remainingAmount
            }
            return lhs.id < rhs.id
        }
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func matchesCurrentScope(_ item: MeBalanceItem, scope: ScopeContext) -> Bool {
        guard let itemScopeType = item.scopeType, let itemScopeId = item.scopeId else {
            return true
        }

        switch scope {
        case .group(let groupId):
            return itemScopeType == .group && itemScopeId == groupId
        case .pair(let pairId):
            return itemScopeType == .pair && itemScopeId == pairId
        }
    }
}

enum ExternalIntentEndpointSupport {
    static func statusEndpoint(
        paymentId: String,
        method _: ExternalPaymentMethod?
    ) -> APIEndpoints.Path {
        .paymentIntent(paymentId: paymentId)
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
