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

    func previewPay(amount: Int, mode: PayMode, target: PayTarget?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let request = PayPreviewRequest(amount: amount, mode: mode, target: target)
            let response: APIResponse<PayPreviewResult> = try await APIClient.shared.request(previewEndpoint(), method: "POST", body: request)
            preview = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    func executePay(amount: Int, mode: PayMode, target: PayTarget?) async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            let request = PayExecuteRequest(amount: amount, mode: mode, target: target, idempotencyKey: nil)
            let response: APIResponse<PayExecutionResult> = try await APIClient.shared.request(executeEndpoint(), method: "POST", body: request)
            execution = response.data
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func previewEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId): return .groupPayPreview(groupId: groupId)
        case .pair(let pairId): return .pairPayPreview(pairId: pairId)
        }
    }

    private func executeEndpoint() -> APIEndpoints.Path {
        switch scope {
        case .group(let groupId): return .groupPayExecute(groupId: groupId)
        case .pair(let pairId): return .pairPayExecute(pairId: pairId)
        }
    }
}
