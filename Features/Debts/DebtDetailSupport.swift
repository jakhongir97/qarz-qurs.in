import Foundation

enum DebtDetailAction: Equatable {
    case finalize
    case accept
    case reject
    case pay
}

struct DebtDetailNextStep: Equatable {
    let subtitle: String
    let buttonTitle: String
    let action: DebtDetailAction
}

struct DebtDetailProgressSnapshot {
    let paidMinorUnits: Int
    let totalMinorUnits: Int
    let progress: Double
    let currencyCode: String

    var paidText: String {
        MoneyCodec.currencyString(fromMinorUnits: paidMinorUnits, code: currencyCode)
    }

    var totalText: String {
        MoneyCodec.currencyString(fromMinorUnits: totalMinorUnits, code: currencyCode)
    }

    var remainingText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: max(totalMinorUnits - paidMinorUnits, 0),
            code: currencyCode
        )
    }

    static func make(
        from obligations: [ObligationSnapshot]?,
        currencyCode: String
    ) -> DebtDetailProgressSnapshot? {
        guard let obligations, !obligations.isEmpty else { return nil }

        let total = obligations.reduce(0) { $0 + $1.amount }
        let paid = obligations.reduce(0) { $0 + ($1.amountPaid ?? 0) }
        let progress = total > 0 ? min(Double(paid) / Double(total), 1.0) : 0

        return DebtDetailProgressSnapshot(
            paidMinorUnits: paid,
            totalMinorUnits: total,
            progress: progress,
            currencyCode: currencyCode
        )
    }
}

struct DebtDetailParticipantPresentation: Identifiable {
    let id: Int
    let displayName: String
    let plannedAmountText: String?

    init(participant: DebtParticipant, currencyCode: String) {
        id = participant.userId
        displayName =
            participant.fullName?.isEmpty == false
            ? participant.fullName ?? ""
            : "member".localized

        if let plannedAmount = participant.plannedAmount {
            plannedAmountText = MoneyCodec.currencyString(
                fromMinorUnits: MoneyCodec.minorUnits(fromMajorString: plannedAmount) ?? 0,
                code: currencyCode
            )
        } else {
            plannedAmountText = nil
        }
    }
}

/// An outstanding obligation, not a completed payment. The figure is what is
/// still owed, so it is labelled as remaining and paired with the planned total
/// instead of standing alone under a "Payment" heading that inverts its meaning.
struct DebtDetailObligationPresentation: Identifiable {
    let id: Int
    let statusText: String
    let remainingText: String
    let totalText: String

    init(obligation: ObligationSnapshot, fallbackCurrencyCode: String) {
        let code = MoneyCodec.normalizedCurrencyCode(obligation.currencyCode) ?? fallbackCurrencyCode
        id = obligation.id
        statusText = obligation.status.title
        remainingText = MoneyCodec.currencyString(
            fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
            code: code
        )
        totalText = MoneyCodec.currencyString(fromMinorUnits: obligation.amount, code: code)
    }
}

struct DebtDetailSnapshot {
    let title: String
    let status: DebtStatus
    let statusText: String
    let amountText: String?
    let modeText: String
    let modeExplanation: String
    let splitTypeText: String?
    let progress: DebtDetailProgressSnapshot?
    let participants: [DebtDetailParticipantPresentation]
    let obligations: [DebtDetailObligationPresentation]
    let nextStep: DebtDetailNextStep?
    let period: String?
    let dueDate: String?
    let overdueBucket: String?
    let acceptanceDocument: ObligationAcceptanceDocument?
    let suggestedPayAmount: Int?
    let canCancel: Bool
    let informationalMessage: String?

    static func make(debt: Debt, currentUserId: Int?) -> DebtDetailSnapshot {
        let suggestedPayAmount = resolveSuggestedPayAmount(debt: debt, currentUserId: currentUserId)
        let currencyCode = resolvedCurrencyCode(for: debt)

        return DebtDetailSnapshot(
            title: debt.title,
            status: debt.status,
            statusText: debt.status.title,
            amountText: resolveAmountText(for: debt, currencyCode: currencyCode),
            modeText: debt.mode.title,
            // The same plain-language line the create form shows, so the mode
            // is not raw jargon on the screen that reports it back.
            modeExplanation: CreateDebtModeCopy.explanation(for: debt.mode),
            splitTypeText: debt.splitType?.title,
            progress: DebtDetailProgressSnapshot.make(
                from: debt.obligations,
                currencyCode: currencyCode
            ),
            participants: (debt.participants ?? []).map {
                DebtDetailParticipantPresentation(participant: $0, currencyCode: currencyCode)
            },
            obligations: (debt.obligations ?? []).map {
                DebtDetailObligationPresentation(obligation: $0, fallbackCurrencyCode: currencyCode)
            },
            nextStep: resolveNextStep(
                debt: debt,
                currentUserId: currentUserId,
                suggestedPayAmount: suggestedPayAmount
            ),
            period: debt.period,
            // A stored "2026-08-01" reads as machine output in every language;
            // show the same locale-aware date the rest of the app uses.
            dueDate: DateParser.parse(debt.dueDate).map(AppDateFormat.date) ?? debt.dueDate,
            overdueBucket: debt.overdue?.bucket,
            acceptanceDocument: debt.acceptanceDocument,
            suggestedPayAmount: suggestedPayAmount,
            canCancel: resolveCanCancel(debt: debt, currentUserId: currentUserId),
            informationalMessage: resolveInformationalMessage(
                status: debt.status,
                suggestedPayAmount: suggestedPayAmount
            )
        )
    }

    private static func resolveAmountText(for debt: Debt, currencyCode: String) -> String? {
        let rawAmount = debt.finalizedAmount ?? debt.targetAmount
        guard let rawAmount else { return nil }

        if let amountMinor = MoneyCodec.minorUnits(fromMajorString: rawAmount) {
            return MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode)
        }

        return "\(rawAmount) \(currencyCode)"
    }

    private static func resolvedCurrencyCode(for debt: Debt) -> String {
        MoneyCodec.normalizedCurrencyCode(debt.currencyCode)
            ?? debt.obligations?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) }.first
            ?? "UZS"
    }

    private static func resolveNextStep(
        debt: Debt,
        currentUserId: Int?,
        suggestedPayAmount: Int?
    ) -> DebtDetailNextStep? {
        switch debt.status {
        case .draft:
            guard debt.creatorId == currentUserId else { return nil }
            return DebtDetailNextStep(
                subtitle: "finalize_debt_desc".localized,
                buttonTitle: "finalize_debt".localized,
                action: .finalize
            )

        case .active, .partiallyAccepted:
            if debt.acceptanceDocument != nil {
                return DebtDetailNextStep(
                    subtitle: "debt_review_terms_desc".localized,
                    buttonTitle: "button_accept_terms".localized,
                    action: .accept
                )
            }
            guard suggestedPayAmount != nil else { return nil }
            return DebtDetailNextStep(
                subtitle: "record_repayment_desc".localized,
                buttonTitle: "record_repayment".localized,
                action: .pay
            )

        case .approvalPending:
            return nil

        case .settled, .cancelled, .rejected:
            return nil
        }
    }

    private static func resolveSuggestedPayAmount(
        debt: Debt,
        currentUserId: Int?
    ) -> Int? {
        guard let currentUserId else { return nil }
        guard let obligations = debt.obligations, !obligations.isEmpty else { return nil }

        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.debtorId == currentUserId || obligation.fromUserId == currentUserId else {
                return partial
            }
            return partial + (obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0))
        }

        return remaining > 0 ? remaining : nil
    }

    private static func resolveCanCancel(
        debt: Debt,
        currentUserId: Int?
    ) -> Bool {
        guard debt.status == .draft else { return false }
        guard let currentUserId else { return false }
        return debt.creatorId == currentUserId
    }

    private static func resolveInformationalMessage(
        status: DebtStatus,
        suggestedPayAmount: Int?
    ) -> String? {
        if status == .active && suggestedPayAmount == nil {
            return "no_open_obligations_debt".localized
        }

        if status == .settled || status == .cancelled || status == .rejected {
            return "debt_inactive".localized
        }

        return nil
    }
}
