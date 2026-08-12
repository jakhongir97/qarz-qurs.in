import Foundation

/// The receipts feature's one source of truth (spec §5 client half, backend §4).
///
/// Shaped like `LedgerStore` on purpose: the same availability discipline (a
/// pre-deploy server 404s the list once and every receipt surface renders
/// NOTHING — never an error banner for a feature the backend has not shipped),
/// the same intent-keyed idempotency, the same session-end reset.
@MainActor
final class CashReceiptsStore: ObservableObject {
    static let shared = CashReceiptsStore()

    @Published private(set) var receipts: [CashReceipt] = []
    @Published private(set) var isLoading = false
    @Published private(set) var hasMore = false
    @Published private(set) var hasLoaded = false
    /// Whether a list load has been ATTEMPTED, however it ended.
    ///
    /// `hasLoaded` latches only on an answer, so one flaky `/me/receipts` — a
    /// transport failure, a 5xx — used to hide "Pul oldim" for the rest of the
    /// screen visit with no error and no retry. A surface that only needs to
    /// know the store has stopped waiting reads this instead; the 404 still
    /// latches `isUnavailable`, which hides the feature on its own.
    @Published private(set) var didAttemptInitialLoad = false
    /// The pre-deploy server: `/me/receipts` 404s. Remembered for the session;
    /// every receipt affordance (the "Pul oldim" button included) hides off it.
    @Published private(set) var isUnavailable = false
    @Published var errorMessage: String?

    private let apiClient: APIClient
    private let idempotencyStore: CashLoanIdempotencyStore
    private let pageSize = 50

    init(
        apiClient: APIClient = .shared,
        idempotencyStore: CashLoanIdempotencyStore = .shared
    ) {
        self.apiClient = apiClient
        self.idempotencyStore = idempotencyStore
    }

    /// Whether receipt UI may render at all. False only after the list load has
    /// actually met a 404 — never optimistically, so one flaky launch cannot
    /// hide a live feature.
    var isAvailable: Bool {
        !isUnavailable
    }

    /// PENDING receipts where this user is the PAYER — the confirm/dispute
    /// inbox (the §5 payer side).
    ///
    /// `payerId` is only the fallback now. Each row carries the server's own
    /// `viewer_role` (§0.0.19), which is why the nil guard is gone: on a cold
    /// start, before `/me` lands, this used to return an empty inbox and the
    /// payer saw no card for money somebody said they had already handed over.
    func pendingReceipts(payerId: Int?) -> [CashReceipt] {
        receipts.filter { $0.isAwaitingPayer && $0.isViewerPayer(currentUserId: payerId) }
    }

    // MARK: - Reads

    func loadInitial(force: Bool = false) async {
        guard !isLoading else { return }
        guard force || !hasLoaded else { return }
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            didAttemptInitialLoad = true
        }

        do {
            let page: CashReceiptsPage = try await apiClient.request(
                .meReceipts(limit: pageSize)
            )
            receipts = page.items
            hasMore = page.hasMore
            hasLoaded = true
            isUnavailable = false
        } catch {
            if Self.isFeatureMissing(error) {
                isUnavailable = true
                hasLoaded = true
                return
            }
            // A quiet inbox refresh must not shout; the surfaces render the
            // message only where a user act asked for the load.
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadMore() async {
        guard !isLoading, hasMore, let last = receipts.last else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page: CashReceiptsPage = try await apiClient.request(
                .meReceipts(limit: pageSize, beforeId: last.id)
            )
            let known = Set(receipts.map(\.id))
            receipts.append(contentsOf: page.items.filter { !known.contains($0.id) })
            hasMore = page.hasMore
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    // MARK: - Creditor side

    /// The allocation preview — advisory display, no side effects, no key.
    func preview(_ request: CreateCashReceiptRequest) async -> CashReceiptPreview? {
        do {
            return try await apiClient.request(.receiptsPreview, method: "POST", body: request)
        } catch {
            // A failed preview never blocks recording; the sheet just shows no
            // breakdown. But it must not pretend either — return nil, render
            // nothing.
            return nil
        }
    }

    /// Records the receipt. The allocation applies to visible balances
    /// IMMEDIATELY server-side, with the `pending_receipt` marker on affected
    /// rows — the client never invents provisional math locally (§5's balance
    /// honesty rule).
    func record(_ request: CreateCashReceiptRequest, formToken: String) async -> CashReceipt? {
        errorMessage = nil
        let intent = request.intent(formToken: formToken)
        do {
            let response: APIResponse<CashReceipt> = try await apiClient.request(
                .receipts,
                method: "POST",
                body: request,
                headers: [APIClientHeaders.idempotencyKey: idempotencyStore.key(for: intent)]
            )
            idempotencyStore.clear(for: intent)
            upsert(response.data)
            return response.data
        } catch {
            if Self.isTerminalRefusal(error) {
                idempotencyStore.clear(for: intent)
            }
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            return nil
        }
    }

    // MARK: - Payer side

    func confirm(receiptId: Int) async -> Bool {
        await resolve(receiptId: receiptId, endpoint: .confirmReceipt(id: receiptId), body: nil)
    }

    func dispute(receiptId: Int, note: String?) async -> Bool {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return await resolve(
            receiptId: receiptId,
            endpoint: .disputeReceipt(id: receiptId),
            body: DisputeCashReceiptRequest(note: trimmed?.isEmpty == true ? nil : trimmed)
        )
    }

    /// Session end.
    func reset() {
        receipts = []
        hasMore = false
        hasLoaded = false
        didAttemptInitialLoad = false
        isUnavailable = false
        errorMessage = nil
        isLoading = false
    }

#if DEBUG
    /// The screenshot rig's seeding path; see `LedgerStore.adoptForDebug`.
    func adoptForDebug(_ seeded: [CashReceipt]) {
        receipts = seeded
        hasLoaded = true
    }
#endif

    // MARK: - Internals

    private func resolve(
        receiptId: Int,
        endpoint: APIEndpoints.Path,
        body: Encodable?
    ) async -> Bool {
        errorMessage = nil
        do {
            let response: APIResponse<CashReceipt> = try await apiClient.request(
                endpoint,
                method: "POST",
                body: body
            )
            upsert(response.data)
            return true
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            // `receipt.already_resolved` means another device beat this tap;
            // the truth is on the server — refetch rather than argue.
            if Self.serverCode(of: error) == "receipt.already_resolved" {
                await loadInitial(force: true)
            }
            return false
        }
    }

    private func upsert(_ receipt: CashReceipt) {
        if let index = receipts.firstIndex(where: { $0.id == receipt.id }) {
            receipts[index] = receipt
        } else {
            receipts.insert(receipt, at: 0)
        }
    }

    private static func serverCode(of error: Error) -> String? {
        guard case APIError.serverError(let payload) = error else { return nil }
        return payload.code
    }

    private static func isTerminalRefusal(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        if payload.code == "receipt.idempotency_key_reused" { return true }
        switch payload.status {
        case 403, 404, 409, 422:
            return true
        default:
            return false
        }
    }

    private static func isFeatureMissing(_ error: Error) -> Bool {
        guard case APIError.serverError(let payload) = error else { return false }
        return payload.status == 404
    }
}
