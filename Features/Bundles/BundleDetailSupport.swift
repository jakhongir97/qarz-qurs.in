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
    /// The currency this screen PRINTS its figures in.
    ///
    /// `summary.currency_code` is not a key the bundle response has ever carried
    /// (GET bundle's summary is {expenses_count, total_planned_amount, total_paid,
    /// totals_by_currency}, ShowExpenseBundleAction.php:99-104; the code only
    /// appears inside `totals_by_currency` at :61 and per expense at :91), so it is
    /// resolved from the rows instead. When even they cannot name one code this
    /// falls back to "UZS" so a label is never empty — which makes it a DISPLAY
    /// value only. Never hand it to the pay flow; use `payCurrencyCode`.
    let currencyCode: String
    /// The same resolution WITHOUT the display fallback: nil when the bundle spans
    /// more than one currency, or when there are no rows to read a code from.
    ///
    /// The pay sheet must take this one. A guessed "UZS" on a mixed bundle is the
    /// same defect the resolved code was introduced to fix — the server would honour
    /// the wrong code and FX-convert against it — and mixed bundles are a supported
    /// shape, not an edge case: FinalizeExpenseBundleAction.php:167-192 buckets the
    /// net position per `currency_code` and materializes one obligation set per
    /// currency. Sending no currency lets the server resolve it from the obligation
    /// being paid; sending the wrong one overrides that with a guess.
    let payCurrencyCode: String?
    let plannedAmountText: String?
    /// Why the hero prints no total, in the one case where withholding it is a
    /// deliberate decision rather than missing data.
    ///
    /// A cross-currency bundle has no single total — minor units are only addable
    /// within one currency — but refusing in silence left the hero's money slot
    /// blank, which reads as a broken screen instead of as a refusal. Nil whenever
    /// `plannedAmountText` is printable, and nil when the summary is simply absent
    /// (nothing to explain there beyond "not loaded").
    let plannedAmountUnavailableNote: String?
    /// The per-currency figures that stand in for the withheld combined total.
    /// Empty unless the bundle is mixed-currency: a single-currency bundle already
    /// prints its total in the hero, and repeating it there would read as a second,
    /// rival number.
    let mixedCurrencyTotals: [BundleCurrencyTotal]
    let paidAmountText: String?
    let statusSteps: [MoneyFlowStep]
    let suggestedPayAmount: Int?
    /// The user's own outstanding share, formatted. The hero shows the bundle
    /// total, but the pay sheet prefills this — the two must not disagree
    /// silently on the same screen.
    let yourShareText: String?
    let nextStep: BundleDetailNextStep?
    let statusFootnote: String?

    /// - Parameter obligationsUnavailable: true when the obligations fetch
    ///   FAILED, as opposed to succeeding with no rows. The two look identical
    ///   from `obligations.isEmpty` and mean opposite things to a payer: an empty
    ///   set says "you owe nothing here", an unknown one says "we could not find
    ///   out". Only the first may produce the "nothing left to do" footnote.
    static func make(
        bundle: ExpenseBundle,
        obligations: [ObligationSnapshot],
        currentUserId: Int?,
        obligationsUnavailable: Bool = false
    ) -> BundleDetailSnapshot {
        let suggestedPay = resolveSuggestedPay(obligations: obligations, currentUserId: currentUserId)
        let suggestedPayAmount = suggestedPay?.amount
        let nextState = resolveNextState(
            bundle: bundle,
            currentUserId: currentUserId,
            suggestedPayAmount: suggestedPayAmount,
            // A nil suggestion carries two opposite meanings and the finalized
            // branch can only read one of them; tell it which case this is.
            hasMixedCurrencyShare: hasMixedCurrencyShare(obligations: obligations, currentUserId: currentUserId),
            obligationsUnavailable: obligationsUnavailable
        )

        let statusPresentation = statusPresentation(for: bundle.status)

        let payCurrencyCode = resolvedCurrencyCode(bundle: bundle, obligations: obligations)
        let currencyCode = payCurrencyCode ?? "UZS"
        // GET bundle leaves `summary.total_planned_amount` / `total_paid` null when
        // the bundle spans more than one currency (only `totals_by_currency` is
        // filled), and the decoder folds null to 0 — so a mixed bundle would claim a
        // combined total of zero. One figure is only honest for one currency.
        let expenseCurrencyCodes: Set<String> = Set((bundle.expenses ?? []).compactMap { $0.currencyCode })
        let isMixedCurrency = expenseCurrencyCodes.count > 1
        let combinableSummary: BundleSummary? = isMixedCurrency ? nil : bundle.summary

        return BundleDetailSnapshot(
            title: bundle.title,
            note: normalizedNote(bundle.note),
            statusText: statusPresentation.text,
            statusIconName: statusPresentation.icon,
            createdAtText: formattedDate(bundle.createdAt),
            expenseCount: bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0,
            currencyCode: currencyCode,
            payCurrencyCode: payCurrencyCode,
            plannedAmountText: combinableSummary.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0.totalPlannedAmount,
                    code: currencyCode
                )
            },
            plannedAmountUnavailableNote: isMixedCurrency
                ? "bundle_mixed_currency_total_note".localized
                : nil,
            mixedCurrencyTotals: isMixedCurrency ? (bundle.summary?.totalsByCurrency ?? []) : [],
            paidAmountText: resolvedPaidAmountText(obligations: obligations, fallbackCurrencyCode: currencyCode),
            statusSteps: statusSteps(for: bundle.status),
            suggestedPayAmount: suggestedPayAmount,
            // Stated in the currency the payer's own open rows name, not in the
            // bundle-wide display fallback — those differ exactly when the bundle
            // is mixed, which is the case that used to print a cross-currency sum.
            yourShareText: suggestedPay.flatMap { pay in
                (pay.currencyCode ?? payCurrencyCode).map {
                    MoneyCodec.currencyString(
                        fromMinorUnits: pay.amount,
                        code: $0
                    )
                }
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

    /// The one currency the bundle's figures are expressed in, or nil when the
    /// payload does not name exactly one.
    ///
    /// `summary` carries the per-currency breakdown but no top-level
    /// `currency_code` (GET bundle only puts the code inside `totals_by_currency`),
    /// so `summary.currencyCode` is nil against the live backend and the old
    /// `?? "UZS"` labelled every USD bundle in soʻm. The expenses — and, once the
    /// bundle is finalized, its obligations — do carry the real code.
    ///
    /// Returning nil rather than "UZS" is the whole point of the optional. Two
    /// cases reach it and neither is a bundle in soʻm:
    ///
    /// - **More than one currency.** A mixed bundle is a first-class shape:
    ///   FinalizeExpenseBundleAction.php:167-192 nets each expense into
    ///   `$netByCurrency[$currency_code]` and creates one obligation set per code.
    ///   There is no single answer to give, and picking one at random is worse than
    ///   admitting that.
    /// - **No rows at all** — an empty draft. Nothing has stated a currency yet.
    ///
    /// The caller decides what to do with nil: `?? "UZS"` is fine for a *label*, and
    /// wrong for anything the server will act on.
    private static func resolvedCurrencyCode(
        bundle: ExpenseBundle,
        obligations: [ObligationSnapshot]
    ) -> String? {
        if let summaryCode = bundle.summary?.currencyCode {
            return summaryCode
        }

        let expenseCurrencies: Set<String> = Set((bundle.expenses ?? []).compactMap { $0.currencyCode })
        if expenseCurrencies.count == 1, let code = expenseCurrencies.first {
            return code
        }
        // An expense list that names two codes is authoritative about the bundle
        // being mixed; falling through to the obligations could then pick up a
        // single-currency slice of it and present that slice's code as the whole
        // bundle's. Only an *unhelpful* expense list (empty, or codes missing from
        // the payload) hands the question on.
        guard expenseCurrencies.count <= 1 else { return nil }

        let obligationCurrencies: Set<String> = Set(obligations.compactMap { $0.currencyCode })
        if obligationCurrencies.count == 1, let code = obligationCurrencies.first {
            return code
        }

        return nil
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
        // A bare ISO8601DateFormatter has no `.withFractionalSeconds`, so any
        // timestamp carrying microseconds parsed as nil and the bundle claimed it
        // had no creation date at all. DateParser walks the fractional, plain,
        // date-only and epoch shapes in one place — every other surface already
        // goes through it.
        guard let date = DateParser.parse(isoString) else { return "—" }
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

    /// The payer's outstanding share, together with the currency it is stated in.
    ///
    /// Returns nil when that cannot be said as ONE figure. Minor units are only
    /// addable within a single currency, and a bundle genuinely can hold a
    /// 100.00 USD row beside a 50 000 UZS one — `FinalizeExpenseBundleAction`
    /// (wepay :167-192) buckets by code for exactly that reason. Summing across
    /// codes produced a number that is not money in any currency, and then printed
    /// it under a single one; the sibling `plannedAmountText` already refuses the
    /// mixed case, and this is the same refusal for the payer's own share.
    private static func resolveSuggestedPay(
        obligations: [ObligationSnapshot],
        currentUserId: Int?
    ) -> (amount: Int, currencyCode: String?)? {
        guard let currentUserId else { return nil }

        // A settled or closed row owes nothing. The bundle-obligations endpoint
        // sends neither `remaining_amount` nor `amount_paid`, so without this
        // guard the fallback below re-asks for the FULL amount of an obligation
        // the server has already marked paid — and keeps the Pay step alive on a
        // bundle whose obligations are all settled.
        let mine = obligations.filter { obligation in
            (obligation.fromUserId == currentUserId || obligation.debtorId == currentUserId)
                && obligation.status == .open
        }

        let codes = Set(mine.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        guard codes.count <= 1 else { return nil }

        let remaining = mine.reduce(0) { partial, obligation in
            let outstanding = obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0)
            return partial + max(outstanding, 0)
        }

        return remaining > 0 ? (remaining, codes.first) : nil
    }

    /// True when the payer's own OPEN rows name more than one currency.
    ///
    /// `resolveSuggestedPay` answers nil both for this bundle and for a payer who
    /// owes nothing at all, and the finalized branch used to read "owes nothing"
    /// into both — telling a debtor who holds a USD row beside a UZS one that the
    /// bundle wanted nothing further from them.
    private static func hasMixedCurrencyShare(
        obligations: [ObligationSnapshot],
        currentUserId: Int?
    ) -> Bool {
        guard let currentUserId else { return false }

        let mine = obligations.filter { obligation in
            (obligation.fromUserId == currentUserId || obligation.debtorId == currentUserId)
                && obligation.status == .open
        }

        return Set(mine.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) }).count > 1
    }

    private static func resolveNextState(
        bundle: ExpenseBundle,
        currentUserId: Int?,
        suggestedPayAmount: Int?,
        hasMixedCurrencyShare: Bool,
        obligationsUnavailable: Bool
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
                // "Bundle is finalized. Keep tracking payments in chat." asserts
                // that nothing is owed. That is only knowable when the obligation
                // set was actually read: with the fetch failed, an absent Pay step
                // is ignorance, not settlement, and the screen must not tell a
                // payer their work is done. The error banner speaks instead.
                guard !obligationsUnavailable else { return (nil, nil) }
                // A share stated in two currencies is not one payable figure — but
                // it is still owed, so the "keep tracking payments" line would read
                // as "you owe nothing". Name the actual reason there is no Pay step.
                guard !hasMixedCurrencyShare else {
                    return (nil, "bundle_mixed_currency_share_note".localized)
                }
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
