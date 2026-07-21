import Foundation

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
    let createdAtText: String
    let expenseCount: Int
    let plannedAmountText: String?
    let paidAmountText: String?
    let statusSteps: [MoneyFlowStep]
    let suggestedPayAmount: Int?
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

        return BundleDetailSnapshot(
            title: bundle.title,
            note: normalizedNote(bundle.note),
            statusText: bundle.status.title,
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
            nextStep: nextState.nextStep,
            statusFootnote: nextState.statusFootnote
        )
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
        let display = DateFormatter()
        display.dateFormat = "MMM d, yyyy"
        return display.string(from: date)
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

            if expenses.allSatisfy({ $0.status == .finalized }) {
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
