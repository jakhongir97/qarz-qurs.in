import Foundation

struct PayFlowLabelValueRow: Identifiable, Equatable {
    let id: String
    let title: String
    let value: String
}

struct PayFlowPreviewPresentation: Equatable {
    let displayCurrencyCode: String
    let summaryRows: [PayFlowLabelValueRow]
}

enum PayFlowBottomPrimaryAction: Equatable {
    case review(title: String, isDisabled: Bool)
    case execute(title: String, isDisabled: Bool, isDimmed: Bool)
}

struct PayFlowBottomBarPresentation: Equatable {
    let showsEditDetails: Bool
    let primaryAction: PayFlowBottomPrimaryAction
    let isLoading: Bool
    /// Why the primary action is grey, in one line, so the payer never has to
    /// guess. `nil` whenever the button is live, whenever a spinner already
    /// explains the wait, or whenever the reason is already stated on screen.
    let disabledReason: String?
}

enum CashPaymentRequestUserAction: String, Identifiable, Equatable {
    case confirm
    case dispute
    case cancel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .confirm: return "button_confirm".localized
        case .dispute: return "button_dispute".localized
        // Never plain "Cancel": the confirmation dialog's dismiss button is
        // already "Cancel", and two identical verbs with opposite meanings
        // is how live requests get killed by accident.
        case .cancel: return "cash_request_cancel_action".localized
        }
    }

    var confirmationTitle: String {
        switch self {
        case .confirm: return "cash_request_confirm_title".localized
        case .dispute: return "cash_request_dispute_title".localized
        case .cancel: return "cash_request_cancel_title".localized
        }
    }

    var confirmationMessage: String {
        switch self {
        case .confirm: return "cash_request_confirm_message".localized
        case .dispute: return "cash_request_dispute_message".localized
        case .cancel: return "cash_request_cancel_message".localized
        }
    }

    /// Trust-critical dialogs should restate the money at stake, not ask a
    /// generic question. Falls back to the plain message when no amount is
    /// resolvable.
    func confirmationMessage(amountText: String?) -> String {
        guard let amountText else { return confirmationMessage }
        switch self {
        case .confirm:
            return String(format: "cash_request_confirm_message_amount".localized, amountText)
        case .dispute:
            return String(format: "cash_request_dispute_message_amount".localized, amountText)
        case .cancel:
            return String(format: "cash_request_cancel_message_amount".localized, amountText)
        }
    }
}

/// What POST /pay actually achieved, read off the request rows the call opened
/// rather than guessed from their absence.
///
/// The call never settles a balance: it opens one cash payment request per
/// receiver, and only a confirm writes the ledger (§7.3). So an empty
/// `cash_payment_requests` is not a completed payment — it is a 200 that left
/// nothing to confirm and nothing recorded.
enum PayExecutionOutcome: Equatable {
    /// Cash is with the receiver; the balance moves when they confirm.
    case awaitingConfirmation
    /// A receiver has confirmed — the only state in which the ledger holds this
    /// money. Reachable on execute only by replaying a key whose request was
    /// already confirmed.
    case recorded
    /// Cancelled, disputed or expired before settlement: the ledger never took it.
    case notRecorded
    /// A fan-out whose receivers disagree — one confirmed, another cancelled. The
    /// backend models this separately (`cashRequestsTopLevelStatus` answers `mixed`
    /// whenever the distinct status count is not 1) because no single verdict is
    /// true of the whole payment, so the card must send the reader to the rows.
    case mixed
    /// Success with no request at all. Nothing to act on and nothing to claim.
    case inconsistent
}

enum CashPaymentRequestActionSupport {
    static func availableActions(
        for request: CashPaymentRequest,
        currentUserId: Int?
    ) -> [CashPaymentRequestUserAction] {
        guard let currentUserId, let status = request.status else { return [] }

        switch status {
        case .pending:
            break
        // Every terminal state is final on the server: confirm, cancel and
        // dispute all answer 409 from here, so offering the button would only
        // buy the payer an error.
        case .confirmed, .cancelled, .disputed, .expired:
            return []
        }

        var actions: [CashPaymentRequestUserAction] = []
        if request.receiverId == currentUserId {
            actions.append(contentsOf: [.confirm, .dispute])
        }
        if request.payerId == currentUserId {
            actions.append(.cancel)
        }
        return actions
    }
}

enum PayFlowComponentSupport {
    /// A cash request is one receiver's share of the handover, and both the
    /// figure and its currency come off the row itself: `amount` and
    /// `currency_code` are the only money fields the formatter emits
    /// (wepay app/Domain/Payments/Support/CashPaymentRequestFormatter.php:27-30).
    /// This used to prefer a `tender_amount`/`tender_currency_code` pair that no
    /// migration ever created, so the headline figure on a money receipt was
    /// read from a permanently-nil field.
    static func cashRequestAmountText(
        _ request: CashPaymentRequest,
        fallbackCurrencyCode: String
    ) -> String? {
        guard let amount = request.amount else { return nil }
        let currencyCode = MoneyCodec.normalizedCurrencyCode(request.currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
            ?? "UZS"
        // The receiver is asked to swear this figure was handed over, so it is
        // stated at full precision when it carries a sub-unit remainder rather
        // than floored to whole soʻm like an ordinary balance row.
        return MoneyCodec.exactCurrencyString(fromMinorUnits: amount, code: currencyCode)
    }

    /// A money status is only worth showing when it can be stated in the payer's
    /// own language. The server's `status_label` is English prose it may reword,
    /// so the code — never the label — picks the wording here, and an unknown
    /// code renders no pill at all rather than a bare "6".
    static func cashRequestStatusLabel(_ status: CashPaymentRequestStatus?) -> String? {
        guard let status else { return nil }

        switch status {
        case .pending:
            return "cash_status_pending".localized
        case .confirmed:
            return "cash_status_confirmed".localized
        case .cancelled:
            return "cash_status_cancelled".localized
        case .disputed:
            return "cash_status_disputed".localized
        case .expired:
            return "cash_status_expired".localized
        }
    }

    /// The rows are the per-receiver truth and they stay fresh through an
    /// in-flow confirm or cancel, so they lead; the response's own
    /// `ledger_status` answers only when no row carries a code the client knows.
    /// Neither is `requests.isEmpty`, which claimed a settled payment out of an
    /// empty list.
    static func executionOutcome(for execution: PayExecutionResult) -> PayExecutionOutcome {
        let requests = execution.cashPaymentRequests ?? []
        guard !requests.isEmpty else { return .inconsistent }

        let statuses = requests.compactMap(\.status)
        // Disagreement outranks every single verdict, but only real disagreement:
        // what splits a payment is whether money reached the ledger, not which of
        // the labels says it did not. Cancelled, disputed and expired are three
        // different statuses that agree — nothing settled — so [3,4,5] is honestly
        // "not recorded". Only a confirmed leg sitting alongside a leg that is not
        // confirmed leaves no verdict true of the whole payment.
        if statuses.contains(.confirmed), statuses.contains(where: { $0 != .confirmed }) {
            return .mixed
        }
        if statuses.contains(.pending) { return .awaitingConfirmation }
        if statuses.contains(.confirmed) { return .recorded }
        if !statuses.isEmpty { return .notRecorded }

        switch execution.ledgerStatus {
        case .recorded:
            return .recorded
        case .notRecorded:
            return .notRecorded
        // With neither a row code nor a ledger word, the only honest reading is
        // the one that promises the payer nothing.
        case .pendingReceiverConfirmation, nil:
            return .awaitingConfirmation
        }
    }

    /// The one-line verdict for an execute outcome. It lives here rather than
    /// inside the result card because two call sites need the same sentence: the
    /// card renders it, and the screen speaks it to VoiceOver the moment the card
    /// appears. A card-private copy is how the failure came to be announced while
    /// the four success outcomes were not announced at all.
    static func outcomeTitle(_ outcome: PayExecutionOutcome) -> String {
        switch outcome {
        case .awaitingConfirmation: return "pay_cash_confirmation_pending".localized
        case .recorded: return "pay_recorded".localized
        case .notRecorded: return "pay_cash_not_recorded".localized
        case .mixed: return "pay_cash_mixed_title".localized
        case .inconsistent: return "pay_cash_no_request_title".localized
        }
    }

    /// §7.3: the handover happened but the ledger could only take part of it,
    /// because the obligation shrank while the request sat pending. Silence here
    /// would leave the receiver believing a debt was cleared that is still open.
    static func cashRequestShortfallText(
        _ request: CashPaymentRequest,
        fallbackCurrencyCode: String
    ) -> String? {
        guard let shortfall = request.shortfallAmount, shortfall > 0 else { return nil }
        let currencyCode = MoneyCodec.normalizedCurrencyCode(request.currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
            ?? "UZS"
        return String(
            format: "pay_cash_shortfall_notice".localized,
            // A shortfall that floors to "0 soʻm" is a warning that denies
            // itself, and this one already passed `shortfall > 0`.
            MoneyCodec.exactCurrencyString(fromMinorUnits: shortfall, code: currencyCode)
        )
    }

    /// Why a handover ended the way it did, in the words of whoever ended it.
    ///
    /// `failure_reason` is the ONLY channel a disputing receiver has back to the
    /// payer — the endpoint takes their `reason` and stores it here
    /// (wepay app/Domain/Payments/Actions/DisputeCashPaymentRequestAction.php:47) —
    /// and until now the field was decoded and drawn nowhere, so "Not recorded"
    /// was the whole of what the payer ever learned.
    ///
    /// The server's own two fallbacks are filtered out rather than shown. Both
    /// are English prose written for logs, and one of them ("Partially
    /// recorded: … minor units …") quotes minor units, which is not a figure any
    /// reader should meet — `cashRequestShortfallText` already states that same
    /// fact as money. What survives the filter is, by construction, text a
    /// person typed.
    static func cashRequestFailureReasonText(_ request: CashPaymentRequest) -> String? {
        guard let reason = request.failureReason?.trimmingCharacters(in: .whitespacesAndNewlines),
              !reason.isEmpty else {
            return nil
        }
        guard reason != "Receiver disputed cash payment.",
              !reason.hasPrefix("Partially recorded:") else {
            return nil
        }
        return String(format: "pay_cash_failure_reason".localized, reason)
    }

    static func previewPresentation(preview: PayPreviewResult) -> PayFlowPreviewPresentation {
        let displayCurrencyCode = MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode)
            ?? "UZS"

        var summaryRows = [
            PayFlowLabelValueRow(
                id: "allocated",
                title: "label_allocated".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: preview.totalAllocated, code: displayCurrencyCode)
            ),
            // NOT `label_left`. `amount_left` is the part of the money the payer
            // tendered that could not be allocated to anything — it is not the
            // remaining balance, which is what `label_left` ("Left") means
            // everywhere else in this flow (PayFlowFixedTargetContextCard). Borrowing
            // that word here told the payer "you still owe this much", the exact
            // opposite of the fact, and could sit one card under "Nothing left to
            // pay for this item".
            PayFlowLabelValueRow(
                id: "left",
                title: "pay_amount_not_allocated".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: preview.amountLeft, code: displayCurrencyCode)
            )
        ]

        if let source = normalizedNonEmpty(preview.sourceCurrencyCode) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "source_currency",
                    title: "label_source_currency".localized,
                    value: source
                )
            )
        }

        if let pay = normalizedNonEmpty(preview.payCurrencyCode) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "pay_currency",
                    title: "label_pay_currency".localized,
                    value: pay
                )
            )
        }

        if let source = MoneyCodec.normalizedCurrencyCode(preview.sourceCurrencyCode),
           let pay = MoneyCodec.normalizedCurrencyCode(preview.payCurrencyCode),
           source != pay,
           let payAmount = preview.totalAllocatedPayAmount {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "pay_equivalent",
                    title: "label_pay_equivalent".localized,
                    value: MoneyCodec.currencyString(fromMinorUnits: payAmount, code: pay)
                )
            )
        }

        if let fxRate = fxRateDisplayValue(
            rate: preview.fxRate,
            sourceCurrencyCode: preview.sourceCurrencyCode,
            payCurrencyCode: preview.payCurrencyCode
        ) {
            summaryRows.append(
                PayFlowLabelValueRow(
                    id: "fx_rate",
                    // Not `label_fx_rate`: "FX" is an English trading
                    // abbreviation the Uzbek string kept verbatim, while the
                    // app's own error copy already says "Ayirboshlash kursi".
                    title: "label_exchange_rate".localized,
                    value: fxRate
                )
            )
        }

        return PayFlowPreviewPresentation(
            displayCurrencyCode: displayCurrencyCode,
            summaryRows: summaryRows
        )
    }

    /// `incompleteReason` is the form's own answer to "why can't I continue?".
    /// Holding the button live and failing on tap trades a visible answer for
    /// an error the payer has to scroll to, so the details stage greys out and
    /// says the reason instead.
    static func bottomBarPresentation(
        stage: PayFlowStage,
        isLoading: Bool,
        isNothingToPayState: Bool,
        incompleteReason: String? = nil
    ) -> PayFlowBottomBarPresentation {
        switch stage {
        case .details:
            return PayFlowBottomBarPresentation(
                showsEditDetails: false,
                primaryAction: .review(
                    title: "button_review_payment".localized,
                    isDisabled: isLoading || incompleteReason != nil
                ),
                isLoading: isLoading,
                disabledReason: isLoading ? nil : incompleteReason
            )
        case .review:
            return PayFlowBottomBarPresentation(
                showsEditDetails: true,
                primaryAction: .execute(
                    title: isNothingToPayState
                        ? "all_settled".localized
                        : "pay_action_record_cash_payment".localized,
                    isDisabled: isLoading || isNothingToPayState,
                    isDimmed: isNothingToPayState
                ),
                isLoading: isLoading,
                // The settled case already carries its own explanatory card
                // directly above the bar; repeating the sentence here would
                // just say it twice.
                disabledReason: nil
            )
        }
    }

    /// The details stage's answer to "why is the button grey?", derived from
    /// the very rule the tap would have failed on so the two can never
    /// disagree. Phrased as a precondition ("… to continue") rather than as
    /// the tap-time error copy, matching every other create form in the app.
    static func detailsIncompleteReason(
        mode: PayMode,
        amountText: String,
        target: PayTarget?
    ) -> String? {
        switch PayFlowAmountSupport.requestAmount(
            mode: mode,
            amountText: amountText,
            target: target
        ) {
        case .value:
            return nil
        case .invalid(let messageKey):
            switch messageKey {
            case "error_select_target":
                return "form_reason_select_target".localized
            default:
                return "form_reason_enter_amount".localized
            }
        }
    }

    /// The reference figures behind the total. They live outside the hero card
    /// so the review sheet has a step between the card and the pinned action
    /// instead of a half-screen of empty background.
    static func reviewDetailRows(preview: PayPreviewResult) -> [PayFlowLabelValueRow] {
        previewPresentation(preview: preview).summaryRows.filter { row in
            switch row.id {
            case "left":
                return preview.amountLeft != 0
            case "fx_rate":
                return true
            default:
                return false
            }
        }
    }

    /// A rate is a relationship between two currencies, so it renders as the
    /// pair it is — "1 USD = 12 850 UZS" — never as the bare server decimal
    /// ("12850.000000000000"), which reads like an amount and says nothing
    /// about which way the conversion points. Grouping and the decimal mark
    /// follow the same money grammar as every other figure on the screen.
    static func fxRateDisplayValue(
        rate: String?,
        sourceCurrencyCode: String?,
        payCurrencyCode: String?
    ) -> String? {
        // Without both currencies the number is unreadable, and a
        // same-currency rate of 1 is pure noise.
        guard let rawRate = nonEmpty(rate),
              let source = MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode),
              let pay = MoneyCodec.normalizedCurrencyCode(payCurrencyCode),
              source != pay else {
            return nil
        }

        guard let decimal = Decimal(string: rawRate, locale: wireLocale) else {
            return "1 \(source) = \(rawRate) \(pay)"
        }

        let rateText = fxRateFormatter.string(from: decimal as NSDecimalNumber) ?? rawRate
        return "1 \(source) = \(rateText) \(pay)"
    }

    private static let wireLocale = Locale(identifier: "en_US_POSIX")

    /// Space grouping like `MoneyCodec.currencyString`, and at most the six
    /// decimals the backend itself keeps — enough for an inverse quote
    /// ("1 UZS = 0,000078 USD") without inventing precision.
    ///
    /// Computed, not a `static let`: an unpinned formatter took the DEVICE decimal
    /// mark while every amount beside it used the in-app one, and a formatter
    /// built once at first use could never follow a later language change.
    private static var fxRateFormatter: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = LocalizationManager.shared.locale
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = " "
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 6
        return formatter
    }

    private static func normalizedNonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(trimmed) ?? trimmed
    }

    private static func nonEmpty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }
}
