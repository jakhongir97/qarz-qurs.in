import Foundation

extension MoneyChatPaymentSupport {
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

    static func targetedPayRequest(for expense: Expense, defaultAmount: Int?) -> MoneyChatTargetedPayRequest {
        targetedPayRequest(
            sourceType: .expense,
            sourceId: expense.id,
            defaultAmount: defaultAmount,
            currencyCode: expenseCurrencyCode(expense)
        )
    }

    static func targetedPayRequest(for debt: Debt, defaultAmount: Int?) -> MoneyChatTargetedPayRequest {
        targetedPayRequest(
            sourceType: .debt,
            sourceId: debt.id,
            defaultAmount: defaultAmount,
            currencyCode: debtCurrencyCode(debt)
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
        displayAmount: Int,
        shareAmount: Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .expense, sourceId: expense.id) {
            return remaining
        }
        guard let currentUserId,
              let net = expenseNetAmount(
                expense: expense,
                userId: currentUserId,
                displayAmount: displayAmount,
                shareAmount: shareAmount
              ),
              net < 0 else { return nil }
        return -net
    }

    /// `totalAmount` is optional for the same reason `debtDisplayAmount` is: a
    /// debt with no stated total offers no amount to prefill. The
    /// `targetRemainingAmount` branch below is unaffected — the server's own pay
    /// preview is authoritative and needs no client-side total at all.
    static func payableAmountForDebt(
        debt: Debt,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        totalAmount: Int?,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .debt, sourceId: debt.id) {
            return remaining
        }
        guard let currentUserId,
              let net = debtNetAmount(
                debt: debt,
                userId: currentUserId,
                totalAmount: totalAmount,
                allowNonParticipantFallback: allowNonParticipantFallback
              ) else { return nil }
        if net < 0 { return -net }
        // The mode gate is NOT the mode-as-direction confusion §5.1 retires — it is
        // load-bearing. Per DebtModeEnum, COLLECT_ONLY expects no repayment at all,
        // while REPAY_EXACT obliges the recipient to return the exact amount. So only
        // under REPAY_EXACT does the party who collected owe a reverse leg it could
        // pay; offering it for COLLECT_ONLY buys a `payment.no_open_obligations` 409.
        // What direction fixes here is only WHO that party is.
        if debt.mode == .repayExact, debt.isCreditor(currentUserId) {
            // The reverse leg is not owed just because the mode says so. The
            // server materializes it only once a collect obligation is settled
            // with money, and only for the amount that actually moved
            // (`AllocateObligationPaymentCoreAction::maybeCreateRepayObligationForSettledDebtCollection`).
            // Without an open row naming this user as the debtor, the Pay button
            // sits on the recipient's own still-open receivable and the tap can
            // only earn a `payment.no_open_obligations` 409. Require that row —
            // and take the figure from it, since the repay claim is what was
            // collected so far, not the debt total.
            guard let reverseLeg = debt.obligations?.first(where: { obligation in
                obligation.status == .open
                    && (obligation.debtorId ?? obligation.fromUserId) == currentUserId
            }) else { return nil }
            let remaining = reverseLeg.remainingAmount ?? reverseLeg.amount
            return remaining > 0 ? remaining : nil
        }
        return nil
    }
}
