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

        return BundleDetailSnapshot(
            title: bundle.title,
            note: normalizedNote(bundle.note),
            statusText: statusPresentation.text,
            statusIconName: statusPresentation.icon,
            createdAtText: formattedDate(bundle.createdAt),
            expenseCount: bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0,
            plannedAmountText: bundle.summary.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0.totalPlannedAmount,
                    code: $0.currencyCode ?? "UZS"
                )
            },
            paidAmountText: bundle.summary.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0.totalPaid,
                    code: $0.currencyCode ?? "UZS"
                )
            },
            statusSteps: statusSteps(for: bundle.status),
            suggestedPayAmount: suggestedPayAmount,
            yourShareText: suggestedPayAmount.map {
                MoneyCodec.currencyString(
                    fromMinorUnits: $0,
                    code: bundle.summary?.currencyCode ?? "UZS"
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
