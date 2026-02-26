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

@MainActor
class PayViewModel: ObservableObject {
    @Published var preview: PayPreviewResult?
    @Published var execution: PayExecutionResult?
    @Published var externalIntent: ExternalPaymentIntent?
    @Published var isLoading = false
    @Published var isLoadingIntentStatus = false
    @Published var errorMessage: String?
    @Published var targetOptions: [PayTargetOption] = []
    @Published var isLoadingTargets = false
    @Published var targetLoadError: String?

    let scope: ScopeContext
    private let apiClient: APIClient
    private var lastExternalIntentMethod: ExternalPaymentMethod?
    private var pendingExecuteRequestFingerprint: ExecuteRequestFingerprint?
    private var pendingExecuteIdempotencyKey: String?

    init(scope: ScopeContext, apiClient: APIClient = .shared) {
        self.scope = scope
        self.apiClient = apiClient
    }

    func fetchTargetOptions(forceRefresh: Bool = false) async {
        guard !isLoadingTargets else { return }
        if !forceRefresh, !targetOptions.isEmpty { return }

        isLoadingTargets = true
        targetLoadError = nil

        do {
            let response: APIResponse<MeBalancesData> = try await apiClient.request(.meBalances(type: .pay))
            targetOptions = buildTargetOptions(from: response.data.items)
            isLoadingTargets = false
            Analytics.track("pay_targets_loaded", properties: ["count": "\(targetOptions.count)"])
        } catch {
            isLoadingTargets = false
            targetLoadError = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("pay_targets_load_failed")
        }
    }

    func previewPay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        do {
            let request = UnifiedPayPreviewRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )
            let response: APIResponse<PayPreviewResult> = try await apiClient.request(
                .unifiedPayPreview,
                method: "POST",
                body: request
            )
            preview = response.data
            isLoading = false
            Analytics.track(
                "pay_preview_success",
                properties: ["mode": mode.rawValue, "allocations": "\(response.data.allocations.count)"]
            )
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_preview_failed", properties: ["mode": mode.rawValue])
            return false
        }
    }

    func executePay(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil
        let requestFingerprint = ExecuteRequestFingerprint(
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
        let idempotencyKey = resolveExecuteIdempotencyKey(for: requestFingerprint)
        do {
            let request = UnifiedPayExecuteRequest(
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode,
                idempotencyKey: idempotencyKey
            )
            let response: APIResponse<PayExecutionResult> = try await apiClient.request(
                .unifiedPayExecute,
                method: "POST",
                body: request
            )
            execution = response.data
            clearPendingExecuteIdempotencyKey()
            isLoading = false
            Analytics.track("pay_execute_success", properties: ["mode": mode.rawValue])
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_execute_failed", properties: ["mode": mode.rawValue])
            return false
        }
    }

    func createExternalIntent(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        method: ExternalPaymentMethod
    ) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        errorMessage = nil

        do {
            let response: APIResponse<ExternalPaymentIntent>
            let request = PaymentIntentRequest(
                method: method,
                scopeType: PayScopeType(scope: scope),
                scopeId: scope.id,
                amount: amount,
                mode: mode,
                target: target,
                payCurrencyCode: payCurrencyCode,
                sourceCurrencyCode: sourceCurrencyCode
            )
            if method == .applePay && APIEndpoints.useLegacyApplePayIntentEndpoint {
                let legacyRequest = ApplePayIntentRequest(
                    scopeType: request.scopeType,
                    scopeId: request.scopeId,
                    amount: request.amount,
                    mode: request.mode,
                    target: request.target,
                    payCurrencyCode: request.payCurrencyCode,
                    sourceCurrencyCode: request.sourceCurrencyCode
                )
                response = try await apiClient.request(.createApplePayIntent, method: "POST", body: legacyRequest)
            } else {
                response = try await apiClient.request(.createPaymentIntent, method: "POST", body: request)
            }

            externalIntent = response.data
            lastExternalIntentMethod = method
            isLoading = false
            Analytics.track("pay_external_intent_created", properties: ["method": method.rawValue])
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_external_intent_failed", properties: ["method": method.rawValue])
            return false
        }
    }

    func refreshExternalIntentStatus() async -> Bool {
        guard !isLoadingIntentStatus else { return false }
        guard let intent = externalIntent else { return false }

        let method = intent.method ?? lastExternalIntentMethod
        let methodValue = method?.rawValue ?? "unknown"

        isLoadingIntentStatus = true
        do {
            let endpoint = externalIntentStatusEndpoint(paymentId: intent.id, method: method)
            let response: APIResponse<ExternalPaymentIntent> = try await apiClient.request(endpoint)
            externalIntent = response.data
            if let resolvedMethod = response.data.method {
                lastExternalIntentMethod = resolvedMethod
            }
            isLoadingIntentStatus = false
            let resolvedMethodValue = response.data.method?.rawValue ?? methodValue
            Analytics.track("pay_external_intent_status_success", properties: ["method": resolvedMethodValue])
            return true
        } catch {
            isLoadingIntentStatus = false
            errorMessage = error.localizedDescription
            Analytics.track("pay_external_intent_status_failed", properties: ["method": methodValue])
            return false
        }
    }

    private func buildTargetOptions(from items: [MeBalanceItem]) -> [PayTargetOption] {
        var deduplicated: [String: PayTargetOption] = [:]

        for item in items {
            if !matchesCurrentScope(item) {
                continue
            }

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

    private func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func matchesCurrentScope(_ item: MeBalanceItem) -> Bool {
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

    private func externalIntentStatusEndpoint(
        paymentId: String,
        method _: ExternalPaymentMethod?
    ) -> APIEndpoints.Path {
        // External intent status is canonicalized on /payments/intents/{id} for every method.
        return .paymentIntent(paymentId: paymentId)
    }

    private func resolveExecuteIdempotencyKey(for fingerprint: ExecuteRequestFingerprint) -> String {
        if pendingExecuteRequestFingerprint == fingerprint,
           let existing = pendingExecuteIdempotencyKey {
            return existing
        }

        let generated = UUID().uuidString
        pendingExecuteRequestFingerprint = fingerprint
        pendingExecuteIdempotencyKey = generated
        return generated
    }

    private func clearPendingExecuteIdempotencyKey() {
        pendingExecuteRequestFingerprint = nil
        pendingExecuteIdempotencyKey = nil
    }
}

#if DEBUG
extension PayViewModel {
    func debugResolveExecuteIdempotencyKey(
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) -> String {
        let fingerprint = ExecuteRequestFingerprint(
            scope: scope,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
        return resolveExecuteIdempotencyKey(for: fingerprint)
    }

    func debugClearExecuteIdempotencyKey() {
        clearPendingExecuteIdempotencyKey()
    }
}
#endif

private struct ExecuteRequestFingerprint: Hashable {
    let scope: ScopeContext
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
}
