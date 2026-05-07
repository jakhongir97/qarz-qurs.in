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

    var paidText: String {
        MoneyCodec.currencyString(fromMinorUnits: paidMinorUnits)
    }

    var totalText: String {
        MoneyCodec.currencyString(fromMinorUnits: totalMinorUnits)
    }

    static func make(from obligations: [ObligationSnapshot]?) -> DebtDetailProgressSnapshot? {
        guard let obligations, !obligations.isEmpty else { return nil }

        let total = obligations.reduce(0) { $0 + $1.amount }
        let paid = obligations.reduce(0) { $0 + ($1.amountPaid ?? 0) }
        let progress = total > 0 ? min(Double(paid) / Double(total), 1.0) : 0

        return DebtDetailProgressSnapshot(
            paidMinorUnits: paid,
            totalMinorUnits: total,
            progress: progress
        )
    }
}

struct DebtDetailParticipantPresentation: Identifiable {
    let id: Int
    let displayName: String
    let plannedAmountText: String?

    init(participant: DebtParticipant) {
        id = participant.userId
        displayName =
            participant.fullName?.isEmpty == false
            ? participant.fullName ?? ""
            : String(format: "user_id_format".localized, participant.userId)

        if let plannedAmount = participant.plannedAmount {
            plannedAmountText = MoneyCodec.currencyString(
                fromMinorUnits: MoneyCodec.minorUnits(fromMajorString: plannedAmount) ?? 0
            )
        } else {
            plannedAmountText = nil
        }
    }
}

struct DebtDetailSnapshot {
    let title: String
    let status: DebtStatus
    let statusText: String
    let amountText: String?
    let statusSteps: [MoneyFlowStep]
    let progress: DebtDetailProgressSnapshot?
    let participants: [DebtDetailParticipantPresentation]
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

        return DebtDetailSnapshot(
            title: debt.title,
            status: debt.status,
            statusText: debt.status.title,
            amountText: resolveAmountText(for: debt),
            statusSteps: makeStatusSteps(for: debt.status),
            progress: DebtDetailProgressSnapshot.make(from: debt.obligations),
            participants: (debt.participants ?? []).map(DebtDetailParticipantPresentation.init),
            nextStep: resolveNextStep(
                debt: debt,
                currentUserId: currentUserId,
                suggestedPayAmount: suggestedPayAmount
            ),
            period: debt.period,
            dueDate: debt.dueDate,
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

    private static func resolveAmountText(for debt: Debt) -> String? {
        let rawAmount = debt.finalizedAmount ?? debt.targetAmount
        guard let rawAmount else { return nil }

        if let amountMinor = MoneyCodec.minorUnits(fromMajorString: rawAmount) {
            return MoneyCodec.currencyString(fromMinorUnits: amountMinor)
        }

        return "\(rawAmount) UZS"
    }

    private static func makeStatusSteps(for status: DebtStatus) -> [MoneyFlowStep] {
        let stage: Int
        switch status {
        case .draft:
            stage = 0
        case .active:
            stage = 1
        case .settled, .cancelled:
            stage = 2
        }

        let labels = [
            "status_drafted".localized,
            "status_active".localized,
            "status_settled".localized
        ]

        return labels.enumerated().map { index, label in
            MoneyFlowStep(
                id: label,
                title: label,
                isDone: index < stage || status == .settled || status == .cancelled,
                isCurrent: (status == .draft || status == .active) && index == stage
            )
        }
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

        case .active:
            if debt.acceptanceDocument != nil {
                return DebtDetailNextStep(
                    subtitle: "Review the obligation terms before obligations are created for you.",
                    buttonTitle: "Accept terms",
                    action: .accept
                )
            }
            guard suggestedPayAmount != nil else { return nil }
            return DebtDetailNextStep(
                subtitle: "record_repayment_desc".localized,
                buttonTitle: "record_repayment".localized,
                action: .pay
            )

        case .settled, .cancelled:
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
        guard debt.status == .active else { return false }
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

        if status == .settled || status == .cancelled {
            return "debt_inactive".localized
        }

        return nil
    }
}

enum DebtCancelReasonCode: String, CaseIterable, Identifiable {
    case userRequest = "user_request"
    case duplicate = "duplicate"
    case enteredByMistake = "entered_by_mistake"
    case ownerDecision = "owner_decision"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .userRequest:
            return "debt_cancel_reason_user_request".localized
        case .duplicate:
            return "debt_cancel_reason_duplicate".localized
        case .enteredByMistake:
            return "debt_cancel_reason_entered_by_mistake".localized
        case .ownerDecision:
            return "debt_cancel_reason_owner_decision".localized
        }
    }
}
