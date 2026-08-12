import Foundation

struct PayTargetOption: Identifiable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int
    /// How many open obligations this one option stands for.
    ///
    /// Usually 1. A bundle can hold several — one per creditor it nets against,
    /// and since §0.0.2c **more than one between the same two people**, because a
    /// participant who accepts after the bundle was finalized gets their own row
    /// rather than a rewrite of anyone else's. Paying the source settles all of
    /// them, so the figure beside it has to be their total.
    let obligationCount: Int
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

    /// Includes the currency because two obligations on one source can be
    /// denominated differently, and those are two different things to pay — the
    /// amount field is interpreted in one currency at a time.
    var id: String { "\(sourceType.rawValue)-\(sourceId)-\(currencyCode)" }

    var target: PayTarget {
        PayTarget(sourceType: sourceType, sourceId: sourceId)
    }

    /// Folds a second obligation on the same source and currency into this one.
    ///
    /// Amounts add. Everything descriptive keeps the row the reader is most
    /// likely to recognise — the oldest, since that is the obligation the source
    /// was created with — except `counterpartyName`, which is dropped once the
    /// rows disagree: naming one creditor beside a total that covers two would be
    /// worse than naming none.
    func merging(_ other: PayTargetOption) -> PayTargetOption {
        let older = DateParser.parse(createdAt)
        let newer = DateParser.parse(other.createdAt)
        let keepsSelf: Bool
        switch (older, newer) {
        case let (.some(lhs), .some(rhs)): keepsSelf = lhs <= rhs
        case (.some, .none): keepsSelf = true
        case (.none, .some): keepsSelf = false
        case (.none, .none): keepsSelf = true
        }
        let base = keepsSelf ? self : other

        return PayTargetOption(
            sourceType: base.sourceType,
            sourceId: base.sourceId,
            obligationCount: obligationCount + other.obligationCount,
            title: base.title,
            subtitle: base.subtitle,
            counterpartyName: counterpartyName == other.counterpartyName ? counterpartyName : nil,
            remainingAmount: remainingAmount + other.remainingAmount,
            currencyCode: base.currencyCode,
            createdAt: base.createdAt,
            // The later of the two: a source is as overdue as its most overdue leg.
            overdue: (overdue?.daysOverdue ?? -1) >= (other.overdue?.daysOverdue ?? -1)
                ? overdue
                : other.overdue
        )
    }
}

/// What a pay sheet is settling, before any target narrows it further.
///
/// §0.0.10 turned the body into a set of filters over one fixed set — the open
/// obligations you owe — and §5.7 names the four screens those filters serve.
/// Three of the four are a choice made *before* the sheet opens, and the sheet
/// used to be able to express only one of them: it took a non-optional
/// `ScopeContext`, so "settle up with Bekzod" and "pay everything you owe" were
/// unreachable bodies, and settling with one person across a pair and a group
/// cost two separate flows.
enum PaySelection: Hashable {
    /// Everything owed inside one pair or one group.
    case scope(ScopeContext)
    /// Everything owed **to one person**, across every scope the two share.
    /// The only filter that spans scopes, and the reason it exists: naming no
    /// scope asserts no membership, so this also settles a debt in a group the
    /// payer has since left.
    case counterparty(userId: Int)
    /// Everything the payer owes anybody — `POST /pay {}`.
    case everything

    /// The scope this selection names, when it names one. Nil is not "no
    /// scope known"; it is "this selection deliberately asserts no membership".
    var scope: ScopeContext? {
        guard case .scope(let scope) = self else { return nil }
        return scope
    }

    var counterpartyUserId: Int? {
        guard case .counterparty(let userId) = self else { return nil }
        return userId
    }
}

/// One person the payer owes inside a selection — the unit the §0.0.10 re-aim
/// is offered in when a scope can no longer be named.
///
/// Deliberately identified by `userId` alone: the re-aim sends
/// `counterparty_user_id`, and a name is only how the payer recognises them.
struct PayScopeCreditor: Identifiable, Hashable {
    let userId: Int
    let name: String?

    var id: Int { userId }

    /// Blocked and missing names both land on the app's placeholder — the name
    /// on this row is already masked by `MeBalanceItem`'s decoder, so nothing
    /// here re-decides it.
    var displayName: String {
        guard let name, !name.isEmpty else { return "user_default_name".localized }
        return name
    }
}

struct PayOperationInput: Hashable {
    let selection: PaySelection
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    /// Whether the request names the scope at all.
    ///
    /// Naming a scope is an assertion that you are in it, and the server checks it
    /// (`403 pair.not_member`, and the group policy requires ACTIVE membership).
    /// Omitting it asserts nothing. `false` is how the retry below re-asks for a
    /// debt in a group the payer has left, which they still owe.
    ///
    /// Meaningless on the two scopeless selections, which never named one.
    let includesScope: Bool

    init(
        selection: PaySelection,
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        includesScope: Bool = true
    ) {
        self.selection = selection
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
        self.includesScope = includesScope
    }

    /// The scoped form, kept because it is what the majority of the app's pay
    /// entry points mean: a sheet opened from inside one pair or one group.
    init(
        scope: ScopeContext,
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        includesScope: Bool = true
    ) {
        self.init(
            selection: .scope(scope),
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            includesScope: includesScope
        )
    }

    var scope: ScopeContext? {
        selection.scope
    }

    var scopeType: PayScopeType? {
        selection.scope.map(PayScopeType.init(scope:))
    }

    var scopeId: Int? {
        selection.scope?.id
    }

    /// What actually goes on the wire (handoff §0.0.10).
    ///
    /// `mode` never does — the server 422s on it — so it is spent here instead,
    /// deciding whether the target becomes `source_type` / `source_id`. In `.all`
    /// the target is dropped, which is the same thing `mode: "all"` used to mean
    /// and the case the server made loud because dropping it *silently* alongside
    /// a target paid everything owed in the scope.
    ///
    /// The filters are named and typed exactly as `GET /me/balances` names and
    /// types them, on purpose: the query that produced the figure on screen is
    /// the body that pays it.
    var filters: PaySelectionFilters {
        PaySelectionFilters(
            // A scoped selection can be re-asked without its scope (see
            // `droppingScope`); a scopeless one never had one to drop.
            scope: includesScope ? selection.scope : nil,
            counterpartyUserId: selection.counterpartyUserId,
            target: mode == .target ? target : nil
        )
    }

    /// The same payment, re-asked without the scope.
    ///
    /// A user who has left or been removed from a group **still owes what they
    /// owed**, but a scoped call for that group now fails the group policy, which
    /// requires ACTIVE membership (handoff §0.0.10). Their own debts never stop
    /// being theirs, so dropping the scope still settles it.
    ///
    /// `nil` unless something else still names what to pay: an unscoped call with
    /// no other filter selects **everything the payer owes anybody**, so a blind
    /// retry would turn one refused group settlement into a full account
    /// settlement. In practice that means the fallback is offered for "pay this
    /// one debt" and withheld for "settle up here" — where a group has no single
    /// counterparty to narrow by, and quietly paying one creditor of several would
    /// be worse than the dead end.
    ///
    /// That second case is not left as a dead end either; it is re-aimed rather
    /// than un-narrowed. See `reaimed(atCounterparty:)`.
    var droppingScope: PayOperationInput? {
        guard includesScope, selection.scope != nil else { return nil }
        let unscoped = PayOperationInput(
            selection: selection,
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode,
            includesScope: false
        )
        guard unscoped.filters.hasNonScopeFilter else { return nil }
        return unscoped
    }

    /// The same payment, aimed at one creditor instead of at the scope.
    ///
    /// This is the other half of §0.0.10's fallback, for the settle-up that
    /// `droppingScope` refuses to take: a scope-only selection has nothing else
    /// narrowing it, so re-asking without the scope would widen the call from one
    /// group to everything the payer owes anybody. `counterparty_user_id` narrows
    /// instead of widening — it is the one filter that asserts no membership, so
    /// it still reaches debts inside a group the payer has left — and it is
    /// **never** substituted for the scope silently: the caller either found
    /// exactly one creditor there, or asked the payer which one they mean.
    ///
    /// It does span scopes, which the refused call did not: this settles what the
    /// payer owes that person everywhere. The payer sees the whole allocation on
    /// the review stage before anything is executed, which is where that widening
    /// is theirs to accept or abandon.
    func reaimed(atCounterparty userId: Int) -> PayOperationInput {
        PayOperationInput(
            selection: .counterparty(userId: userId),
            amount: amount,
            mode: mode,
            target: target,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
    }

    func makePreviewRequest() -> UnifiedPayPreviewRequest {
        UnifiedPayPreviewRequest(
            filters: filters,
            amount: amount,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
    }

    func makeExecuteRequest(
        paymentChannel: PaymentChannel,
        idempotencyKey: String
    ) -> UnifiedPayExecuteRequest {
        UnifiedPayExecuteRequest(
            filters: filters,
            amount: amount,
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
    /// What the SCREEN asked for. This is the match key, so an execute can only
    /// run against the sheet state the payer was looking at.
    let input: PayOperationInput
    /// What actually reached the server. Identical to `input` except when the
    /// scoped preview was refused and the unscoped retry answered instead
    /// (`PayOperationInput.droppingScope`). The execute has to repeat the call
    /// that produced these figures, not the one that failed.
    let effectiveInput: PayOperationInput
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
        for request: PayPreviewRequestRevision,
        effectiveInput: PayOperationInput? = nil
    ) -> PayReviewedSnapshot? {
        guard isCurrent(request) else { return nil }
        let snapshot = PayReviewedSnapshot(
            revision: request.revision,
            input: request.input,
            effectiveInput: effectiveInput ?? request.input,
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

/// The identity of one `POST /pay`, as the *selection it sends* rather than as
/// the form the payer filled in.
///
/// It has to be the selection now. Since §0.0.10 a key is looked up **per payer,
/// globally**, so it names a request outright — reusing one for a different
/// selection replays the original and pays nothing new. Two form states that
/// resolve to the same five filters are therefore the same request, and two that
/// resolve to different filters must never share a key.
///
/// `mode` is gone from here for the same reason it is gone from the wire: it
/// carried no information the filters do not already carry.
struct ExecuteRequestFingerprint: Hashable {
    let filters: PaySelectionFilters
    let amount: Int?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let paymentChannel: PaymentChannel
}

extension ExecuteRequestFingerprint {
    init(input: PayOperationInput, paymentChannel: PaymentChannel) {
        self.init(
            filters: input.filters,
            amount: input.amount,
            payCurrencyCode: input.payCurrencyCode,
            sourceCurrencyCode: input.sourceCurrencyCode,
            paymentChannel: paymentChannel
        )
    }
}

extension ExecuteRequestFingerprint {
    /// A deterministic identity for this request, safe to persist.
    ///
    /// Deliberately not `hashValue`: Swift seeds hashing per process, so the same
    /// fingerprint hashes differently after a relaunch — precisely the case the
    /// store below has to survive. Every component here has a stable raw value.
    ///
    /// The `v2` prefix is what stops a key persisted by an older build from being
    /// reused. Those keys were minted for the pre-§0.0.10 body (scope in the URL,
    /// `mode`, nested `target`) — a body this server now answers with a 422 — so a
    /// stored key can only correspond to an attempt that never reached the new
    /// endpoint. Letting the two formats collide would be the worse failure: a key
    /// resolved for one selection and spent on another replays somebody else's
    /// selection and pays nothing the payer asked for.
    var stableKey: String {
        [
            "v2",
            filters.stableKey,
            amount.map(String.init) ?? "-",
            payCurrencyCode ?? "-",
            sourceCurrencyCode ?? "-",
            paymentChannel.rawValue
        ].joined(separator: "|")
    }
}

/// The `POST /pay` idempotency key, kept alive past the sheet that minted it.
///
/// It used to live in `PayViewModel`, which `PayFlowView` creates fresh on every
/// `.sheet` presentation. So a cash settlement that timed out in transit — the
/// one case idempotency exists for — lost its key the moment the sheet closed,
/// and reopening it sent the identical request under a NEW uuid. The server
/// treated that as a second execute and opened a duplicate pending handover
/// (`ExecutePayCoreAction` matches replays on the key alone), while the first
/// one still held the reservation, so neither could ever be confirmed and the
/// cash became permanently unrecordable.
///
/// Persisted, the same fingerprint resolves to the same uuid across sheet
/// dismissal and app relaunch, and the server takes its `idempotent_replay`
/// path and returns the original request.
///
/// Not namespaced by user id: `AppState.clearLocalSessionState()` purges the
/// whole store when a session ends, which gives the same guarantee — a second
/// account can never replay the first account's key — without threading a user
/// id through `PayViewModel` and its three call sites.
final class ExecuteIdempotencyStore {
    static let shared = ExecuteIdempotencyStore()

    private static let defaultsKey = "pay_execute_idempotency_keys_v1"
    /// A ceiling so an abandoned key cannot be replayed against a much later
    /// request that happens to fingerprint identically.
    private static let maxAge: TimeInterval = 24 * 60 * 60

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private struct Entry: Codable {
        let key: String
        let createdAt: Date
    }

    func resolve(for fingerprint: ExecuteRequestFingerprint) -> String {
        var entries = loadEntries()
        let stableKey = fingerprint.stableKey

        if let existing = entries[stableKey],
           Date().timeIntervalSince(existing.createdAt) < Self.maxAge {
            return existing.key
        }

        let generated = UUID().uuidString
        entries[stableKey] = Entry(key: generated, createdAt: Date())
        save(entries)
        return generated
    }

    /// Called once the server has given a terminal answer for this request, so a
    /// later, genuinely new payment with the same shape mints a fresh key rather
    /// than replaying a settled one.
    func clear(for fingerprint: ExecuteRequestFingerprint) {
        var entries = loadEntries()
        guard entries.removeValue(forKey: fingerprint.stableKey) != nil else { return }
        save(entries)
    }

    /// Session teardown. See the note on namespacing above.
    func clearAll() {
        defaults.removeObject(forKey: Self.defaultsKey)
    }

    private func loadEntries() -> [String: Entry] {
        guard let data = defaults.data(forKey: Self.defaultsKey),
              let decoded = try? JSONDecoder().decode([String: Entry].self, from: data) else {
            return [:]
        }
        // Drop anything past the ceiling on every read, so the store cannot grow
        // without bound on a device that pays often.
        let now = Date()
        return decoded.filter { now.timeIntervalSince($0.value.createdAt) < Self.maxAge }
    }

    private func save(_ entries: [String: Entry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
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
    /// - Parameter selection: what the sheet is settling. The picker must list
    ///   exactly the rows that selection would pay and nothing else — an option
    ///   the body's own filters would exclude is a target the user can choose
    ///   and then watch the preview ignore.
    ///
    ///   `.scope` narrows to one pair or group, as it always did.
    ///   `.counterparty` narrows to the debts owed to that person — **across
    ///   scopes**, which is the filter's whole reason for existing, so the scope
    ///   test is deliberately not applied. `.everything` narrows nothing.
    static func build(from items: [MeBalanceItem], selection: PaySelection) -> [PayTargetOption] {
        var deduplicated: [String: PayTargetOption] = [:]

        for item in items {
            switch selection {
            case .scope(let scope):
                guard matchesCurrentScope(item, scope: scope) else { continue }
            case .counterparty(let userId):
                // Without this the settle-up-with-a-person sheet listed every
                // debt the payer owed ANYBODY, and with one option it
                // auto-selects — so opening "Settle up with Bekzod" could arm a
                // target that is Aziza's debt, which `counterparty_user_id`
                // would then decline to pay.
                guard item.counterpartyUserId == userId else { continue }
            case .everything:
                break
            }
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
                obligationCount: 1,
                title: title,
                subtitle: subtitle,
                counterpartyName: nonEmpty(item.counterpartyFullName),
                remainingAmount: remainingAmount,
                currencyCode: currencyCode,
                createdAt: item.createdAt,
                overdue: item.overdue
            )

            // `/me/balances` rows are per OBLIGATION, and several can share one
            // source: a bundle nets against every creditor it covers, and §0.0.2c
            // lets it hold two rows between the same two people. This used to keep
            // whichever row was LARGER, so the picker named one figure while
            // `POST /pay {source_type, source_id}` settled the lot — the payer was
            // shown less than the tap would actually request, and a bundle they
            // had "paid in full" stayed open. Summing is what the button does.
            let key = option.id
            if let existing = deduplicated[key] {
                deduplicated[key] = existing.merging(option)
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

    /// The distinct people the payer owes among these rows, in the order the
    /// server returned them.
    ///
    /// Built from the raw balance items rather than from `build`'s options on
    /// purpose: options are folded per source, and a bundle that nets against
    /// two creditors folds into one option that names neither (see
    /// `PayTargetOption.merging`). Losing a creditor here would let the §0.0.10
    /// re-aim auto-retry against "the only creditor" when there were two, and
    /// settle half of what the payer asked to settle.
    ///
    /// Rows with nothing left to pay are skipped: a settled obligation is not
    /// somebody to be re-aimed at.
    static func creditors(from items: [MeBalanceItem], selection: PaySelection) -> [PayScopeCreditor] {
        var seen: Set<Int> = []
        var creditors: [PayScopeCreditor] = []

        for item in items {
            switch selection {
            case .scope(let scope):
                guard matchesCurrentScope(item, scope: scope) else { continue }
            case .counterparty(let userId):
                guard item.counterpartyUserId == userId else { continue }
            case .everything:
                break
            }
            guard let userId = item.counterpartyUserId else { continue }
            let remainingAmount = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
            guard remainingAmount > 0 else { continue }
            guard seen.insert(userId).inserted else { continue }
            creditors.append(
                PayScopeCreditor(userId: userId, name: nonEmpty(item.counterpartyFullName))
            )
        }

        return creditors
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
