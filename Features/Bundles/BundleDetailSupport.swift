import Foundation

/// Whether a bundle's expenses satisfy the server's finalize precondition.
///
/// The API finalizes a bundle whose expenses are finalized *or* partially
/// accepted; gating on `.finalized` alone stranded the creator behind
/// "finalize every expense first" for an expense that is already finalized and
/// cannot be finalized again. Two surfaces ask this question — bundle detail
/// and the chat bubble's Finalize affordance — so the rule lives in one place
/// rather than being spelled out (and drifting) at each call site.
enum BundleFinalizeRule {
    static func isBundleReady(_ expense: Expense) -> Bool {
        switch expense.status {
        case .finalized, .partiallyAccepted:
            return true
        default:
            return false
        }
    }

    static func canFinalize(expenses: [Expense]) -> Bool {
        !expenses.isEmpty && expenses.allSatisfy(isBundleReady)
    }
}

enum BundleDetailAction: Equatable {
    case addExpenses
    case finalize
    case pay
}

struct BundleDetailNextStep: Equatable {
    let subtitle: String
    let buttonTitle: String
    let action: BundleDetailAction
}

struct BundleDetailSnapshot {
    let title: String
    let note: String?
    let statusText: String
    let statusIconName: String
    let createdAtText: String
    let expenseCount: Int
    let plannedAmountText: String?
    let paidAmountText: String?
    let statusSteps: [MoneyFlowStep]
    let suggestedPayAmount: Int?
    /// The user's own outstanding share, formatted. The hero shows the bundle
    /// total, but the pay sheet prefills this — the two must not disagree
    /// silently on the same screen.
    let yourShareText: String?
    let nextStep: BundleDetailNextStep?
    let statusFootnote: String?

    static func make(
        bundle: ExpenseBundle,
        obligations: [ObligationSnapshot],
        currentUserId: Int?
    ) -> BundleDetailSnapshot {
        let suggestedPayAmount = resolveSuggestedPayAmount(obligations: obligations, currentUserId: currentUserId)
        let nextState = resolveNextState(
            bundle: bundle,
            currentUserId: currentUserId,
            suggestedPayAmount: suggestedPayAmount
        )

        let statusPresentation = statusPresentation(for: bundle.status)

        let currencyCode = resolvedCurrencyCode(bundle: bundle, obligations: obligations)
        // GET bundle leaves `summary.total_planned_amount` / `total_paid` null when
        // the bundle spans more than one currency (only `totals_by_currency` is
        // filled), and the decoder folds null to 0 — so a mixed bundle would claim a
        // combined total of zero. One figure is only honest for one currency.
        let expenseCurrencyCodes: Set<String> = Set((bundle.expenses ?? []).compactMap { $0.currencyCode })
        let combinableSummary: BundleSummary? = expenseCurrencyCodes.count <= 1 ? bundle.summary : nil

        return BundleDetailSnapshot(
            title: bundle.title,
            note: normalizedNote(bundle.note),
            statusText: statusPresentation.text,
            statusIconName: statusPresentation.icon,
            createdAtText: formattedDate(bundle.createdAt),
            expenseCount: bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0,
            plannedAmountText: combinableSummary.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0.totalPlannedAmount,
                    code: currencyCode
                )
            },
            paidAmountText: resolvedPaidAmountText(obligations: obligations, fallbackCurrencyCode: currencyCode),
            statusSteps: statusSteps(for: bundle.status),
            suggestedPayAmount: suggestedPayAmount,
            yourShareText: suggestedPayAmount.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0,
                    code: currencyCode
                )
            },
            nextStep: nextState.nextStep,
            statusFootnote: nextState.statusFootnote
        )
    }

    // Pending must never wear the finished state's clothes: the checkmark is
    // reserved for settled bundles, and a finalized-but-unsettled bundle reads
    // as an explicit waiting state (clock, "Awaiting settlement").
    private static func statusPresentation(for status: BundleStatus) -> (text: String, icon: String) {
        switch status {
        case .draft:
            return ("bundle_status_draft".localized, "pencil.circle.fill")
        case .finalized:
            return ("bundle_status_awaiting_settlement".localized, "clock.fill")
        case .settled:
            return ("status_settled".localized, "checkmark.circle.fill")
        }
    }

    /// The one currency the bundle's figures are expressed in.
    ///
    /// `summary` carries the per-currency breakdown but no top-level
    /// `currency_code` (GET bundle only puts the code inside `totals_by_currency`),
    /// so `summary.currencyCode` is nil against the live backend and the old
    /// `?? "UZS"` labelled every USD bundle in soʻm. The expenses — and, once the
    /// bundle is finalized, its obligations — do carry the real code.
    private static func resolvedCurrencyCode(
        bundle: ExpenseBundle,
        obligations: [ObligationSnapshot]
    ) -> String {
        if let summaryCode = bundle.summary?.currencyCode {
            return summaryCode
        }

        let expenseCurrencies: Set<String> = Set((bundle.expenses ?? []).compactMap { $0.currencyCode })
        if expenseCurrencies.count == 1, let code = expenseCurrencies.first {
            return code
        }

        let obligationCurrencies: Set<String> = Set(obligations.compactMap { $0.currencyCode })
        if obligationCurrencies.count == 1, let code = obligationCurrencies.first {
            return code
        }

        return "UZS"
    }

    /// Money actually paid on THIS bundle, or nil when the ledger the client can
    /// see cannot state it.
    ///
    /// It deliberately does not read `summary.total_paid`. That field sums the
    /// allocation ledger of the *expenses'* own obligations, and a bundled expense
    /// can never have one: attaching an expense refuses with 409
    /// `expense_bundle.expense_obligations_already_paid` if a payment exists and
    /// deletes the per-expense obligations otherwise, and the obligation
    /// materializer skips any expense carrying a `bundle_id`. Payments land on the
    /// bundle's own EXPENSE_BUNDLE obligations instead — so the summary figure is
    /// structurally zero, and rendering it under "Paid" told a fully settled bundle
    /// that nothing had ever been paid.
    ///
    /// GET bundle obligations omits `amount_paid` and `remaining_amount` today, so
    /// only a settled row states its paid amount with certainty. When any row is
    /// unknown the figure is withheld rather than understated: a hidden stat is
    /// recoverable, a wrong money fact is not.
    private static func resolvedPaidAmountText(
        obligations: [ObligationSnapshot],
        fallbackCurrencyCode: String
    ) -> String? {
        guard !obligations.isEmpty else { return nil }

        let currencies: Set<String> = Set(obligations.compactMap { $0.currencyCode })
        guard currencies.count <= 1 else { return nil }

        var total = 0
        for obligation in obligations {
            guard let paid = knownPaidAmount(for: obligation) else { return nil }
            total += paid
        }

        return MoneyCodec.currencyString(
            fromMinorUnits: total,
            code: currencies.first ?? fallbackCurrencyCode
        )
    }

    private static func knownPaidAmount(for obligation: ObligationSnapshot) -> Int? {
        if let amountPaid = obligation.amountPaid {
            return max(amountPaid, 0)
        }
        if let remaining = obligation.remainingAmount {
            return max(obligation.amount - remaining, 0)
        }
        // Without the paid columns only a settled row is unambiguous: it is paid in
        // full. An open row may be untouched or partly paid, and the two must not
        // be reported as the same number.
        return obligation.status == .settled ? max(obligation.amount, 0) : nil
    }

    private static func normalizedNote(_ note: String?) -> String? {
        guard let note else { return nil }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func formattedDate(_ isoString: String?) -> String {
        guard let isoString else { return "—" }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else { return "—" }
        return AppDateFormat.date(date)
    }

    private static func statusSteps(for status: BundleStatus) -> [MoneyFlowStep] {
        let labels = [
            "status_drafted".localized,
            "status_finalized".localized,
            "status_settled".localized
        ]

        let stage: Int
        switch status {
        case .draft:
            stage = 0
        case .finalized:
            stage = 1
        case .settled:
            stage = 2
        }

        return labels.enumerated().map { index, label in
            MoneyFlowStep(
                id: label,
                title: label,
                isDone: index < stage || status == .settled,
                isCurrent: status != .settled && index == stage
            )
        }
    }

    private static func resolveSuggestedPayAmount(
        obligations: [ObligationSnapshot],
        currentUserId: Int?
    ) -> Int? {
        guard let currentUserId else { return nil }

        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.fromUserId == currentUserId || obligation.debtorId == currentUserId else {
                return partial
            }
            // A settled or closed row owes nothing. The bundle-obligations endpoint
            // sends neither `remaining_amount` nor `amount_paid`, so without this
            // guard the fallback below re-asks for the FULL amount of an obligation
            // the server has already marked paid — and keeps the Pay step alive on a
            // bundle whose obligations are all settled.
            guard obligation.status == .open else { return partial }
            let outstanding = obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0)
            return partial + max(outstanding, 0)
        }

        return remaining > 0 ? remaining : nil
    }

    private static func resolveNextState(
        bundle: ExpenseBundle,
        currentUserId: Int?,
        suggestedPayAmount: Int?
    ) -> (nextStep: BundleDetailNextStep?, statusFootnote: String?) {
        switch bundle.status {
        case .draft:
            guard bundle.creatorId == currentUserId else {
                return (nil, "bundle_creator_only_finalize".localized)
            }

            let expenses = bundle.expenses ?? []
            if expenses.isEmpty {
                return (
                    BundleDetailNextStep(
                        subtitle: "bundle_step_add_expenses".localized,
                        buttonTitle: "add_expenses".localized,
                        action: .addExpenses
                    ),
                    nil
                )
            }

            if BundleFinalizeRule.canFinalize(expenses: expenses) {
                return (
                    BundleDetailNextStep(
                        subtitle: "bundle_step_finalize".localized,
                        buttonTitle: "finalize_bundle".localized,
                        action: .finalize
                    ),
                    nil
                )
            }

            return (nil, "finalize_expenses_first".localized)

        case .finalized:
            guard suggestedPayAmount != nil else {
                return (nil, "bundle_finalized".localized)
            }
            return (
                BundleDetailNextStep(
                    subtitle: "bundle_step_pay".localized,
                    buttonTitle: "pay_bundle".localized,
                    action: .pay
                ),
                nil
            )

        case .settled:
            return (nil, "bundle_settled".localized)
        }
    }
}
