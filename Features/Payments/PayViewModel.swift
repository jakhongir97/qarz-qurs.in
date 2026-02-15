import Foundation

@MainActor
class PayViewModel: ObservableObject {
    @Published var preview: PayPreviewResult?
    @Published var execution: PayExecutionResult?
    @Published var isLoading = false
    @Published var errorMessage: String?

    let scope: ScopeContext

    init(scope: ScopeContext) {
        self.scope = scope
    }

    func previewPay(amount: Int?, mode: PayMode, target: PayTarget?, payCurrencyCode: String?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<PayPreviewResult>
            if let amount {
                let request = PayPreviewRequest(
                    amount: amount,
                    mode: mode,
                    target: target,
                    payCurrencyCode: payCurrencyCode
                )
                response = try await APIClient.shared.request(scopedPreviewEndpoint(), method: "POST", body: request)
            } else {
                let request = UnifiedPayPreviewRequest(
                    scopeType: PayScopeType(scope: scope),
                    scopeId: scope.id,
                    amount: nil,
                    mode: mode,
                    target: target,
                    payCurrencyCode: payCurrencyCode
                )
                response = try await APIClient.shared.request(.unifiedPayPreview, method: "POST", body: request)
            }
            preview = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func executePay(amount: Int?, mode: PayMode, target: PayTarget?, payCurrencyCode: String?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<PayExecutionResult>
            if let amount {
                let request = PayExecuteRequest(
                    amount: amount,
                    mode: mode,
                    target: target,
                    payCurrencyCode: payCurrencyCode,
                    idempotencyKey: nil
                )
                response = try await APIClient.shared.request(scopedExecuteEndpoint(), method: "POST", body: request)
            } else {
                let request = UnifiedPayExecuteRequest(
                    scopeType: PayScopeType(scope: scope),
                    scopeId: scope.id,
                    amount: nil,
                    mode: mode,
                    target: target,
                    payCurrencyCode: payCurrencyCode,
                    idempotencyKey: nil
                )
                response = try await APIClient.shared.request(.unifiedPayExecute, method: "POST", body: request)
            }
            execution = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func scopedPreviewEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .groupPayPreview(groupId: groupId)
        case .pair(let pairId):
            return .pairPayPreview(pairId: pairId)
        }
    }

    private func scopedExecuteEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId):
            return .groupPayExecute(groupId: groupId)
        case .pair(let pairId):
            return .pairPayExecute(pairId: pairId)
        }
    }
}
