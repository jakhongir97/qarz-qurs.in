import Foundation

struct MoneyChatTargetedPayDefaults {
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct MoneyChatTargetedPayRequest: Identifiable {
    let id = UUID()
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

enum MoneyChatPaymentSupport {
    static func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        return MoneyCodec.minorUnits(fromMajorString: amount)
    }

    static func expenseDisplayAmount(_ expense: Expense) -> Int {
        if expense.totalPaid > 0 { return expense.totalPaid }
        if expense.plannedAmount > 0 { return expense.plannedAmount }
        return 0
    }

    static func debtDisplayAmount(_ debt: Debt, fallbackAmount: Int?) -> Int {
        if let value = parseAmount(debt.finalizedAmount) { return value }
        if let value = parseAmount(debt.targetAmount) { return value }
        if let perMember = parseAmount(debt.perMemberAmount),
           let count = debt.participants?.count,
           count > 0 {
            return perMember * count
        }
        if let perMember = parseAmount(debt.perMemberAmount) { return perMember }
        if let fallbackAmount { return fallbackAmount }
        return 0
    }

    static func netAmount(from obligations: [ObligationSnapshot], userId: Int) -> Int? {
        var net = 0
        var involved = false
        for obligation in obligations {
            let amount = obligation.remainingAmount ?? obligation.amount
            if obligation.creditorId == userId || obligation.toUserId == userId {
                net += amount
                involved = true
            }
            if obligation.debtorId == userId || obligation.fromUserId == userId {
                net -= amount
                involved = true
            }
        }
        return involved ? net : nil
    }

    static func participantUserIds(from obligations: [ObligationSnapshot]?) -> [Int] {
        guard let obligations, !obligations.isEmpty else { return [] }
        return obligations.flatMap { obligation -> [Int] in
            var ids: [Int] = []
            if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                ids.append(debtorId)
            }
            if let creditorId = obligation.creditorId ?? obligation.toUserId {
                ids.append(creditorId)
            }
            return ids
        }
    }

    static func currencyCode(from obligations: [ObligationSnapshot]?) -> String? {
        guard let obligations else { return nil }
        let codes = Set(obligations.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        return codes.count == 1 ? codes.first : nil
    }

    static func expenseCurrencyCode(_ expense: Expense) -> String? {
        expense.currencyCode ?? currencyCode(from: expense.obligations)
    }

    static func debtCurrencyCode(_ debt: Debt) -> String? {
        debt.currencyCode ?? currencyCode(from: debt.obligations)
    }

    static func debtNetAmountWithoutObligations(
        debt: Debt,
        userId: Int,
        totalAmount: Int,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        guard totalAmount > 0 else { return nil }
        if debt.borrowerId == userId { return totalAmount }
        if let participants = debt.participants {
            if let match = participants.first(where: { $0.userId == userId }),
               let planned = parseAmount(match.plannedAmount) {
                return -planned
            }
            return allowNonParticipantFallback ? -totalAmount : nil
        }
        return -totalAmount
    }

    static func expenseNetAmount(
        expense: Expense,
        userId: Int,
        displayAmount: Int,
        shareAmount: Int?
    ) -> Int? {
        if let obligations = expense.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        guard displayAmount > 0, let shareAmount else { return nil }
        return expense.creatorId == userId ? displayAmount - shareAmount : -shareAmount
    }

    static func debtNetAmount(
        debt: Debt,
        userId: Int,
        totalAmount: Int,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        if let obligations = debt.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        return debtNetAmountWithoutObligations(
            debt: debt,
            userId: userId,
            totalAmount: totalAmount,
            allowNonParticipantFallback: allowNonParticipantFallback
        )
    }

    static func targetedPayDefaults(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayDefaults {
        MoneyChatTargetedPayDefaults(
            target: PayTarget(sourceType: sourceType, sourceId: sourceId),
            defaultAmount: defaultAmount,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    static func targetedPayRequest(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayRequest {
        let defaults = targetedPayDefaults(
            sourceType: sourceType,
            sourceId: sourceId,
            defaultAmount: defaultAmount,
            currencyCode: currencyCode
        )
        return MoneyChatTargetedPayRequest(
            target: defaults.target,
            defaultAmount: defaults.defaultAmount,
            defaultPayCurrencyCode: defaults.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaults.defaultSourceCurrencyCode
        )
    }

    static func targetRemainingAmount(
        options: [PayTargetOption],
        sourceType: ObligationSourceType,
        sourceId: Int
    ) -> Int? {
        guard let option = options.first(where: { option in
            option.sourceType == sourceType && option.sourceId == sourceId
        }) else {
            return nil
        }
        let remaining = max(option.remainingAmount, 0)
        return remaining > 0 ? remaining : nil
    }

    static func payableAmountForExpense(
        expense: Expense,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        netAmount: (Expense, Int) -> Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .expense, sourceId: expense.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(expense, currentUserId),
              net < 0 else { return nil }
        return -net
    }

    static func payableAmountForDebt(
        debt: Debt,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        debtDisplayAmount: () -> Int,
        netAmount: (Debt, Int) -> Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .debt, sourceId: debt.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(debt, currentUserId) else { return nil }
        if net < 0 { return -net }
        if debt.mode == .repayExact, debt.borrowerId == currentUserId {
            let fallback = debtDisplayAmount()
            return fallback > 0 ? fallback : nil
        }
        return nil
    }
}
