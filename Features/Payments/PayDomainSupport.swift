import Foundation

struct PayTargetOption: Identifiable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int
    let title: String
    let subtitle: String?
    /// The actual person on the other side, kept separate from `subtitle`
    /// (which may fall back to a scope title) so trust-critical copy like
    /// "Waiting for X to confirm" never names a group as a person.
    let counterpartyName: String?
    let remainingAmount: Int
    let currencyCode: String
    let createdAt: String?
    /// How late this obligation is, straight off the balance item the option was
    /// built from (`overdue` on every `/me/balances` row, wepay
    /// app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:204). The
    /// bucket token is rendered through `ObligationOverduePresentation`, the same
    /// mapping the debt and expense screens use, so the picker never invents a
    /// second vocabulary for lateness.
    let overdue: OverdueMetadata?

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
            sourceCurrencyCode: sourceCurrencyCode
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
            paymentChannel: paymentChannel,
            idempotencyKey: idempotencyKey
        )
    }

}

struct PayPreviewRequestRevision: Hashable {
    let revision: Int
    let input: PayOperationInput
}

/// The preview the payer actually looked at, pinned to the revision it was
/// requested under. Nothing on the wire ties an execute back to a preview — the
/// server issues no review token — so this pairing is purely client-side: it is
/// what stops an execute from running against figures the payer never saw.
struct PayReviewedSnapshot: Hashable {
    let revision: Int
    let input: PayOperationInput
    let preview: PayPreviewResult
}

struct PayReviewState: Equatable {
    private(set) var revision = 0
    private(set) var reviewedSnapshot: PayReviewedSnapshot?

    mutating func beginPreview(for input: PayOperationInput) -> PayPreviewRequestRevision {
        advanceRevision()
        reviewedSnapshot = nil
        return PayPreviewRequestRevision(revision: revision, input: input)
    }

    mutating func invalidate() {
        advanceRevision()
        reviewedSnapshot = nil
    }

    func isCurrent(_ request: PayPreviewRequestRevision) -> Bool {
        request.revision == revision
    }

    mutating func accept(
        _ preview: PayPreviewResult,
        for request: PayPreviewRequestRevision
    ) -> PayReviewedSnapshot? {
        guard isCurrent(request) else { return nil }
        let snapshot = PayReviewedSnapshot(
            revision: request.revision,
            input: request.input,
            preview: preview
        )
        reviewedSnapshot = snapshot
        return snapshot
    }

    func executableSnapshot(matching input: PayOperationInput) -> PayReviewedSnapshot? {
        guard let reviewedSnapshot, reviewedSnapshot.input == input else { return nil }
        return reviewedSnapshot
    }

    private mutating func advanceRevision() {
        revision &+= 1
    }
}

struct ExecuteRequestFingerprint: Hashable {
    let scope: ScopeContext
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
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
                "allocations": "\(preview.allocations.count)"
            ],
            fxRate: preview.fxRate
        )
    }

    static func previewFailureProperties(input: PayOperationInput) -> [String: String] {
        properties(
            base: ["mode": input.mode.rawValue],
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
                "payment_channel": paymentChannel.rawValue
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
            guard let currencyCode = item.displayCurrencyCode else { continue }

            let title = nonEmpty(item.title)
                ?? nonEmpty(item.sourceTitle)
                ?? sourceType.title

            let subtitle = nonEmpty(item.counterpartyFullName)
                ?? nonEmpty(item.scopeTitle)
                ?? item.scopeType?.title

            let option = PayTargetOption(
                sourceType: sourceType,
                sourceId: sourceId,
                title: title,
                subtitle: subtitle,
                counterpartyName: nonEmpty(item.counterpartyFullName),
                remainingAmount: remainingAmount,
                currencyCode: currencyCode,
                createdAt: item.createdAt,
                overdue: item.overdue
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

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
