import Foundation

struct PayAllocation: Codable, Identifiable, Hashable {
    let obligationId: Int
    /// Which pair or group this line came from (handoff §0.0.10, §10.1).
    ///
    /// New, and it exists because a settle can now span scopes: `{"counterparty_user_id": 45}`
    /// covers a pair *and* a group in one call, and without these two the payer
    /// could not tell which of the resulting cash requests a line belonged to.
    /// Both stay optional — a scoped call has always been able to omit what the
    /// URL already said.
    let scopeType: ScopeType?
    let scopeId: Int?
    /// Optional (handoff §19.1): an unknown source type must cost this
    /// allocation its type label, not the whole pay preview — the amounts are
    /// what the payer is confirming, and they decode untouched.
    let sourceType: ObligationSourceType?
    let sourceId: Int
    let sourceTitle: String?
    let creditorId: Int
    let currencyCode: String?
    let remainingBefore: Int
    let allocateAmount: Int
    let remainingAfter: Int

    /// `obligation_id` alone stopped being unique the moment one response could
    /// carry lines from two scopes; the scope is what disambiguates them in a
    /// `ForEach`.
    var id: String {
        [
            String(obligationId),
            scopeType.map { String($0.rawValue) } ?? "-",
            scopeId.map(String.init) ?? "-"
        ].joined(separator: ":")
    }

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case sourceTitle = "source_title"
        case creditorId = "creditor_id"
        case currencyCode = "currency_code"
        case remainingBefore = "remaining_before"
        case allocateAmount = "allocate_amount"
        case remainingAfter = "remaining_after"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        // Lenient: unknown costs the field, never the preview (handoff §19.1).
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decode(Int.self, forKey: .sourceId)
        // The debt or expense title the creditor typed, printed on every line of
        // the settle-review sheet. It is the only authored string in this payload,
        // and `/pay/preview` runs no `maskPayload` over it — so the local
        // blocked-id set and the sentinel are the whole defence, exactly as
        // `MeBalanceItem.sourceTitle` already does it.
        //
        // `authorId: nil` because the payload names no author for the title: the
        // creditor is the likeliest writer but a group expense can be entered by
        // someone else, and guessing wrong would either leak or over-mask. The
        // sentinel arm still catches anything the server did replace.
        sourceTitle = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .sourceTitle),
            authorId: nil
        )
        creditorId = try container.decode(Int.self, forKey: .creditorId)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        remainingBefore = try container.decodeMinorUnits(forKey: .remainingBefore)
        allocateAmount = try container.decodeMinorUnits(forKey: .allocateAmount)
        remainingAfter = try container.decodeMinorUnits(forKey: .remainingAfter)
    }
}

struct PayPreviewResult: Codable, Hashable {
    /// The filters the server actually applied, `null` for each one omitted
    /// (handoff §0.0.10). Optional because a server older than that deploy sends
    /// no such key.
    let selection: PaySelectionEcho?
    let allocations: [PayAllocation]
    let totalAllocated: Int
    let amountLeft: Int
    let requestedAmount: Int?
    let requestedPayAmount: Int?
    let totalAllocatedPayAmount: Int?
    let amountLeftPayAmount: Int?
    let sourceCurrencyCode: String?
    let sourceCurrencyCodeFilter: String?
    let payCurrencyCode: String?
    let fxRate: String?

    // POST /pay/preview answers with the allocation plan and the fx figures and
    // nothing else. It never issued a review token, so hard-decoding one turned
    // every 200 into a keyNotFound and every settle attempt into a generic error.
    enum CodingKeys: String, CodingKey {
        case allocations, selection
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
        case requestedAmount = "requested_amount"
        case requestedPayAmount = "requested_pay_amount"
        case totalAllocatedPayAmount = "total_allocated_pay_amount"
        case amountLeftPayAmount = "amount_left_pay_amount"
        case sourceCurrencyCode = "source_currency_code"
        case sourceCurrencyCodeFilter = "source_currency_code_filter"
        case payCurrencyCode = "pay_currency_code"
        case fxRate = "fx_rate"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `try?`: an unreadable echo is worth losing, the allocation plan the
        // payer is about to confirm is not.
        selection = try? container.decodeIfPresent(PaySelectionEcho.self, forKey: .selection)
        allocations = try container.decodeIfPresent([PayAllocation].self, forKey: .allocations) ?? []
        totalAllocated = try container.decodeMinorUnits(forKey: .totalAllocated)
        amountLeft = try container.decodeMinorUnits(forKey: .amountLeft)
        requestedAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedAmount)
        requestedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedPayAmount)
        totalAllocatedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .totalAllocatedPayAmount)
        amountLeftPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .amountLeftPayAmount)
        sourceCurrencyCode = Self.decodeStringOrNumber(container: container, key: .sourceCurrencyCode)
        sourceCurrencyCodeFilter = MoneyCodec.normalizedCurrencyCode(
            Self.decodeStringOrNumber(container: container, key: .sourceCurrencyCodeFilter)
        )
        payCurrencyCode = Self.decodeStringOrNumber(container: container, key: .payCurrencyCode)
        fxRate = Self.decodeStringOrNumber(container: container, key: .fxRate)
    }

    private static func decodeStringOrNumber(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> String? {
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return normalized.isEmpty ? nil : normalized
        }
        if let decimalValue = try? container.decodeIfPresent(Decimal.self, forKey: key) {
            return NSDecimalNumber(decimal: decimalValue).stringValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return String(intValue)
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return formattedNumberString(from: doubleValue)
        }
        return nil
    }

    private static func formattedNumberString(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 12
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}

/// What POST /pay did to the ledger, in the server's own vocabulary.
///
/// The call itself never settles anything: it opens one cash payment request per
/// receiver and the ledger entry is written only when that receiver confirms, so
/// `pending_receiver_confirmation` is the answer to a first-time execute and
/// `recorded` only ever comes back from replaying a key whose request was
/// already confirmed. Anything unrecognised decodes to `nil` rather than
/// throwing — one new server word must not cost the payer their receipt.
enum PayLedgerStatus: String, Codable, Hashable {
    case pendingReceiverConfirmation = "pending_receiver_confirmation"
    case recorded
    case notRecorded = "not_recorded"
}

struct PayExecutionResult: Codable, Hashable {
    let success: Bool?
    let status: String?
    let message: String?
    let paymentMethod: String?
    let settlementType: String?
    let ledgerStatus: PayLedgerStatus?
    let moneyMovementStatus: String?
    let qarzQursInitiatedMoneyMovement: Bool?
    let idempotentReplay: Bool?
    /// Every `*Amount`/`totalAllocated`/`amountLeft` figure here is in the
    /// **source** currency — the currency the obligations are denominated in —
    /// because that is the amount `ExecutePayAction` hands the core action
    /// (wepay app/Domain/Payments/Actions/ExecutePayAction.php:78-93). The
    /// `*PayAmount` twins are the same figures converted into the pay currency
    /// (same file:114-125). Reading one with the other's currency is the whole
    /// class of bug this pair exists to prevent.
    let requestedAmount: Int?
    let totalAllocated: Int?
    let amountLeft: Int?
    let requestedPayAmount: Int?
    let totalAllocatedPayAmount: Int?
    let amountLeftPayAmount: Int?
    let sourceCurrencyCode: String?
    let sourceCurrencyCodeFilter: String?
    let payCurrencyCode: String?
    /// `null` whenever source and pay currency are the same — the server only
    /// quotes a rate when it actually converted
    /// (wepay app/Domain/Payments/Actions/Core/PreparePayAmountAction.php:107-109).
    let fxRate: String?
    let allocations: [PayAllocation]?
    let executed: [PaymentExecution]?
    /// **One per receiver, per scope** since §0.0.10 — so a settle-up that spans a
    /// pair and a group with the same person yields two, each carrying its own
    /// `scope_type` / `scope_id` and each confirmed separately. Nothing here may
    /// assume a single element.
    let cashPaymentRequests: [CashPaymentRequest]?
    /// The filters the server applied, echoed back (§0.0.10).
    let selection: PaySelectionEcho?

    enum CodingKeys: String, CodingKey {
        case success, status, message, allocations, executed, selection
        case paymentMethod = "payment_method"
        case settlementType = "settlement_type"
        case ledgerStatus = "ledger_status"
        case moneyMovementStatus = "money_movement_status"
        case qarzQursInitiatedMoneyMovement = "qarz_qurs_initiated_money_movement"
        case idempotentReplay = "idempotent_replay"
        case cashPaymentRequests = "cash_payment_requests"
        case requestedAmount = "requested_amount"
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
        case requestedPayAmount = "requested_pay_amount"
        case totalAllocatedPayAmount = "total_allocated_pay_amount"
        case amountLeftPayAmount = "amount_left_pay_amount"
        case sourceCurrencyCode = "source_currency_code"
        case sourceCurrencyCodeFilter = "source_currency_code_filter"
        case payCurrencyCode = "pay_currency_code"
        case fxRate = "fx_rate"
    }

    init(
        success: Bool?,
        status: String?,
        message: String?,
        ledgerStatus: PayLedgerStatus?,
        requestedAmount: Int?,
        totalAllocated: Int?,
        amountLeft: Int?,
        requestedPayAmount: Int?,
        totalAllocatedPayAmount: Int?,
        amountLeftPayAmount: Int?,
        sourceCurrencyCode: String?,
        payCurrencyCode: String?,
        fxRate: String?,
        allocations: [PayAllocation]?,
        executed: [PaymentExecution]?,
        cashPaymentRequests: [CashPaymentRequest]?,
        paymentMethod: String? = nil,
        settlementType: String? = nil,
        moneyMovementStatus: String? = nil,
        qarzQursInitiatedMoneyMovement: Bool? = nil,
        idempotentReplay: Bool? = nil,
        sourceCurrencyCodeFilter: String? = nil,
        selection: PaySelectionEcho? = nil
    ) {
        self.success = success
        self.status = status
        self.message = message
        self.paymentMethod = paymentMethod
        self.settlementType = settlementType
        self.ledgerStatus = ledgerStatus
        self.moneyMovementStatus = moneyMovementStatus
        self.qarzQursInitiatedMoneyMovement = qarzQursInitiatedMoneyMovement
        self.idempotentReplay = idempotentReplay
        self.requestedAmount = requestedAmount
        self.totalAllocated = totalAllocated
        self.amountLeft = amountLeft
        self.requestedPayAmount = requestedPayAmount
        self.totalAllocatedPayAmount = totalAllocatedPayAmount
        self.amountLeftPayAmount = amountLeftPayAmount
        self.sourceCurrencyCode = MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode)
        self.sourceCurrencyCodeFilter = MoneyCodec.normalizedCurrencyCode(sourceCurrencyCodeFilter)
        self.payCurrencyCode = MoneyCodec.normalizedCurrencyCode(payCurrencyCode)
        self.fxRate = fxRate
        self.allocations = allocations
        self.executed = executed
        self.cashPaymentRequests = cashPaymentRequests
        self.selection = selection
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        success = try container.decodeIfPresent(Bool.self, forKey: .success)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        // `message` is English server prose that may be reworded at any time, so
        // it stays a diagnostic — it is never rendered.
        message = try container.decodeIfPresent(String.self, forKey: .message)
        paymentMethod = try container.decodeIfPresent(String.self, forKey: .paymentMethod)
        settlementType = try container.decodeIfPresent(String.self, forKey: .settlementType)
        ledgerStatus = try? container.decodeIfPresent(PayLedgerStatus.self, forKey: .ledgerStatus)
        moneyMovementStatus = try container.decodeIfPresent(String.self, forKey: .moneyMovementStatus)
        qarzQursInitiatedMoneyMovement = try container.decodeIfPresent(
            Bool.self,
            forKey: .qarzQursInitiatedMoneyMovement
        )
        idempotentReplay = try container.decodeIfPresent(Bool.self, forKey: .idempotentReplay)
        // `try?`: an unreadable echo is worth losing, the receipt is not.
        selection = try? container.decodeIfPresent(PaySelectionEcho.self, forKey: .selection)
        requestedAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedAmount)
        totalAllocated = try container.decodeMinorUnitsIfPresent(forKey: .totalAllocated)
        amountLeft = try container.decodeMinorUnitsIfPresent(forKey: .amountLeft)
        requestedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedPayAmount)
        totalAllocatedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .totalAllocatedPayAmount)
        amountLeftPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .amountLeftPayAmount)
        sourceCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .sourceCurrencyCode)
        )
        sourceCurrencyCodeFilter = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .sourceCurrencyCodeFilter)
        )
        payCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .payCurrencyCode)
        )
        // A rate is a high-precision decimal string on the wire, but the pair
        // history has carried it as a bare number too, so it decodes flexibly
        // and is never parsed into a Double.
        fxRate = try container.decodeFlexibleStringIfPresent(forKey: .fxRate)
        allocations = try container.decodeIfPresent([PayAllocation].self, forKey: .allocations)
        executed = try container.decodeIfPresent([PaymentExecution].self, forKey: .executed)
        cashPaymentRequests = try container.decodeIfPresent([CashPaymentRequest].self, forKey: .cashPaymentRequests)
    }

    func replacingCashPaymentRequests(_ requests: [CashPaymentRequest]) -> PayExecutionResult {
        PayExecutionResult(
            success: success,
            status: status,
            message: message,
            ledgerStatus: ledgerStatus,
            requestedAmount: requestedAmount,
            totalAllocated: totalAllocated,
            amountLeft: amountLeft,
            requestedPayAmount: requestedPayAmount,
            totalAllocatedPayAmount: totalAllocatedPayAmount,
            amountLeftPayAmount: amountLeftPayAmount,
            sourceCurrencyCode: sourceCurrencyCode,
            payCurrencyCode: payCurrencyCode,
            fxRate: fxRate,
            allocations: allocations,
            executed: executed,
            cashPaymentRequests: requests,
            paymentMethod: paymentMethod,
            settlementType: settlementType,
            moneyMovementStatus: moneyMovementStatus,
            qarzQursInitiatedMoneyMovement: qarzQursInitiatedMoneyMovement,
            idempotentReplay: idempotentReplay,
            sourceCurrencyCodeFilter: sourceCurrencyCodeFilter,
            selection: selection
        )
    }
}

/// The cash-request lifecycle, wire-encoded as the backend's integer codes.
///
/// The payload also carries a `status_label`, but that is English prose the
/// contract reserves the right to reword, so it must never reach a screen: the
/// code is the fact, and the client owns the wording in all three languages.
enum CashPaymentRequestStatus: Int, Codable, Hashable {
    case pending = 1
    case confirmed = 2
    case cancelled = 3
    case disputed = 4
    case expired = 5
}

struct CashPaymentRequestAllocation: Codable, Identifiable, Hashable {
    let obligationId: Int
    let sourceType: ObligationSourceType?
    let sourceId: Int?
    let creditorId: Int?
    let debtorId: Int?
    let amount: Int?
    let currencyCode: String?

    var id: Int { obligationId }

    enum CodingKeys: String, CodingKey {
        case amount
        case obligationId = "obligation_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case currencyCode = "currency_code"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        // Lenient: unknown costs the field, never the row (handoff §19.1).
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(obligationId, forKey: .obligationId)
        try container.encodeIfPresent(sourceType, forKey: .sourceType)
        try container.encodeIfPresent(sourceId, forKey: .sourceId)
        try container.encodeIfPresent(creditorId, forKey: .creditorId)
        try container.encodeIfPresent(debtorId, forKey: .debtorId)
        try container.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
    }
}

struct CashPaymentRequest: Codable, Identifiable, Hashable {
    let id: Int
    let status: CashPaymentRequestStatus?
    let statusLabel: String?
    let payerId: Int?
    let receiverId: Int?
    /// This receiver's share of the handover — a payment that fans out across
    /// several creditors becomes one request each.
    let amount: Int?
    /// What the payer originally asked to settle, before that split, so a single
    /// row can still say what the whole payment was for.
    let requestedAmount: Int?
    /// The part of `amount` a confirm could not apply because the obligation
    /// shrank while the request was pending (netting, consolidation, another
    /// payment). Non-zero means the cash changed hands but the ledger only took
    /// part of it, which the receiver has to be told.
    let shortfallAmount: Int?
    /// The obligations' own currency, copied straight off the allocation row
    /// when the request is opened (wepay
    /// app/Domain/Payments/Actions/Core/ExecutePayCoreAction.php:302), and the
    /// only currency this row's `amount` is ever denominated in.
    ///
    /// There is deliberately no tender/FX trio here. `tender_amount`,
    /// `tender_currency_code` and `reviewed_fx_rate` were decoded for a schema
    /// that does not exist: the live `cash_payment_requests` table has only
    /// `amount`, `requested_amount`, `shortfall_amount` and `currency_code`
    /// (wepay database/migrations/2026_05_02_000003_create_cash_payment_requests_tables.php
    /// plus 2026_07_26_3000_add_cash_payment_request_reservation_columns.php),
    /// and `CashPaymentRequestFormatter::format` emits no such keys
    /// (wepay app/Domain/Payments/Support/CashPaymentRequestFormatter.php:21-45).
    /// They came from the hand-authored `backend/` snapshot in this repo, which
    /// is not the contract. Reading `tenderAmount ?? amount` meant the receipt's
    /// headline figure was sourced from a field that is always nil.
    let currencyCode: String?
    let idempotencyKey: String?
    let allocations: [CashPaymentRequestAllocation]?
    /// Null even on a successful confirm when nothing could be applied, so it is
    /// never a success signal — `status` is the only one.
    let confirmedPaymentId: Int?
    let failureReason: String?
    let scopeType: PayScopeType?
    let scopeId: Int?
    /// When the payer opened the request. `created_at` is only the fallback: the
    /// cash-request formatter emits `requested_at` and no row timestamp at all,
    /// which is why these rows used to render dateless.
    let requestedAt: String?
    let createdAt: String?
    let updatedAt: String?
    let confirmedAt: String?
    let cancelledAt: String?
    let disputedAt: String?
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case id, status, amount, allocations
        case statusLabel = "status_label"
        case payerId = "payer_id"
        case receiverId = "receiver_id"
        case requestedAmount = "requested_amount"
        case shortfallAmount = "shortfall_amount"
        case currencyCode = "currency_code"
        case idempotencyKey = "idempotency_key"
        case confirmedPaymentId = "confirmed_payment_id"
        case failureReason = "failure_reason"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case requestedAt = "requested_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case confirmedAt = "confirmed_at"
        case cancelledAt = "cancelled_at"
        case disputedAt = "disputed_at"
        case expiresAt = "expires_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        status = container.decodeCashPaymentRequestStatusIfPresent(forKey: .status)
        statusLabel = try container.decodeIfPresent(String.self, forKey: .statusLabel)
        payerId = try container.decodeIfPresent(Int.self, forKey: .payerId)
        receiverId = try container.decodeIfPresent(Int.self, forKey: .receiverId)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        requestedAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedAmount)
        shortfallAmount = try container.decodeMinorUnitsIfPresent(forKey: .shortfallAmount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        idempotencyKey = try container.decodeIfPresent(String.self, forKey: .idempotencyKey)
        allocations = try container.decodeIfPresent([CashPaymentRequestAllocation].self, forKey: .allocations)
        confirmedPaymentId = try container.decodeIfPresent(Int.self, forKey: .confirmedPaymentId)
        // `failure_reason` is the app's ONLY free-text field with neither
        // server-side profanity screening nor server-side block masking — handoff
        // §13.8.1, leak (b). `CashPaymentRequestFormatter::format` (wepay
        // app/Domain/Payments/Support/CashPaymentRequestFormatter.php:34) emits it
        // verbatim, and `GetPairHistoryAction`'s `AUTHORED_TEXT` map (`:44-58`)
        // has no `cash_payment_request` entry at all, so the pair timeline renders
        // a blocked person's sentence in full today. There is no `reason` key on
        // this model and never was: the dispute reason reaches the client here.
        //
        // Who typed it is decidable from `status`, so this attributes rather than
        // guesses: dispute writes the RECEIVER's sentence
        // (DisputeCashPaymentRequestAction.php:48), cancel writes the PAYER's
        // (CancelCashPaymentRequestAction.php:48). On a confirm the string is not
        // a person's text at all but the server's own shortfall statement
        // (ConfirmCashPaymentRequestAction.php:106-109) — a money fact, and rule
        // 14 is that a block hides words, never money — so it is attributed to
        // nobody and only the sentinel could suppress it. When the status is
        // unreadable the two counterparties cannot be told apart, and free text
        // here can only have come from one of them, so either one being blocked
        // is enough.
        let decodedFailureReason = try container.decodeIfPresent(String.self, forKey: .failureReason)
        let reasonAuthorId: Int?
        switch status {
        case .some(.disputed):
            reasonAuthorId = receiverId
        case .some(.cancelled):
            reasonAuthorId = payerId
        case .some(.confirmed), .some(.expired), .some(.pending):
            reasonAuthorId = nil
        case .none:
            reasonAuthorId = BlockedContentMasking.isAuthorBlocked(payerId) ? payerId : receiverId
        }
        failureReason = BlockedContentMasking.maskAuthored(
            decodedFailureReason,
            authorId: reasonAuthorId
        )
        scopeType = try container.decodeIfPresent(PayScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        let decodedCreatedAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        requestedAt = try container.decodeIfPresent(String.self, forKey: .requestedAt) ?? decodedCreatedAt
        createdAt = decodedCreatedAt
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
        confirmedAt = try container.decodeIfPresent(String.self, forKey: .confirmedAt)
        cancelledAt = try container.decodeIfPresent(String.self, forKey: .cancelledAt)
        disputedAt = try container.decodeIfPresent(String.self, forKey: .disputedAt)
        expiresAt = try container.decodeIfPresent(String.self, forKey: .expiresAt)
    }

    /// Hand-written so the money fields survive a round trip. The synthesized encoder
    /// writes `amount` as a bare `Int` of MINOR units, but `decodeMinorUnits` reads a
    /// bare integer as MAJOR units (Contract §1: money is always a major-unit decimal
    /// string on the wire) — so encode-then-decode multiplied every amount by 100. That
    /// is only reachable through the local persistence in `AppState`, which is exactly
    /// where a silent 100x on a pending cash handover would be worst.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(status?.rawValue, forKey: .status)
        try container.encodeIfPresent(statusLabel, forKey: .statusLabel)
        try container.encodeIfPresent(payerId, forKey: .payerId)
        try container.encodeIfPresent(receiverId, forKey: .receiverId)
        try container.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try container.encodeMinorUnitsIfPresent(requestedAmount, forKey: .requestedAmount)
        try container.encodeMinorUnitsIfPresent(shortfallAmount, forKey: .shortfallAmount)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encodeIfPresent(idempotencyKey, forKey: .idempotencyKey)
        try container.encodeIfPresent(allocations, forKey: .allocations)
        try container.encodeIfPresent(confirmedPaymentId, forKey: .confirmedPaymentId)
        try container.encodeIfPresent(failureReason, forKey: .failureReason)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encodeIfPresent(scopeId, forKey: .scopeId)
        try container.encodeIfPresent(requestedAt, forKey: .requestedAt)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(confirmedAt, forKey: .confirmedAt)
        try container.encodeIfPresent(cancelledAt, forKey: .cancelledAt)
        try container.encodeIfPresent(disputedAt, forKey: .disputedAt)
        try container.encodeIfPresent(expiresAt, forKey: .expiresAt)
    }
}

/// The one field `POST /cash-payment-requests/{id}/dispute` accepts.
///
/// Trimmed and capped client-side to the same 255 the request rule enforces, so
/// a receiver who writes past the limit gets their sentence stored rather than a
/// 422 for a field they were never told had one. Empty stays `nil`: the server
/// then falls back to its canned sentence, which is the honest outcome when the
/// receiver chose to say nothing.
struct CashPaymentRequestDisputeBody: Encodable {
    let reason: String?

    static var reasonMaxLength: Int { CreateDebtFieldLimits.cashPaymentRequestReason }

    init(reason: String?) {
        let trimmed = reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        // `ComposerTextClamp` rather than `prefix`: Laravel's `max:` counts code
        // points and `String.prefix` counts grapheme clusters, so a reason built
        // from emoji passed this clamp and still came back 422 — the exact bug
        // every other composer in the app already cites.
        self.reason = trimmed.isEmpty
            ? nil
            : ComposerTextClamp.clamped(trimmed, to: Self.reasonMaxLength)
    }

    enum CodingKeys: String, CodingKey {
        case reason
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(reason, forKey: .reason)
    }
}

struct CashPaymentRequestResponse: Decodable {
    let data: CashPaymentRequest

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(CashPaymentRequest.self, forKey: .data)
        } else {
            data = try CashPaymentRequest(from: decoder)
        }
    }
}

struct PaymentExecution: Codable, Hashable, Identifiable {
    let paymentId: Int
    let obligationId: Int
    let payerId: Int
    let amount: Int
    let paidAt: String?
    let obligationAmount: Int?
    let obligationAmountPaid: Int?
    let obligationRemaining: Int?
    let obligationStatus: Int?
    let idempotencyKey: String?

    var id: Int { paymentId }

    enum CodingKeys: String, CodingKey {
        case paymentId = "payment_id"
        case obligationId = "obligation_id"
        case payerId = "payer_id"
        case amount
        case paidAt = "paid_at"
        case obligationAmount = "obligation_amount"
        case obligationAmountPaid = "obligation_amount_paid"
        case obligationRemaining = "obligation_remaining"
        case obligationStatus = "obligation_status"
        case idempotencyKey = "idempotency_key"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        paymentId = try container.decode(Int.self, forKey: .paymentId)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        payerId = try container.decode(Int.self, forKey: .payerId)
        amount = try container.decodeMinorUnits(forKey: .amount)
        paidAt = try container.decodeIfPresent(String.self, forKey: .paidAt)
        obligationAmount = try container.decodeMinorUnitsIfPresent(forKey: .obligationAmount)
        obligationAmountPaid = try container.decodeMinorUnitsIfPresent(forKey: .obligationAmountPaid)
        obligationRemaining = try container.decodeMinorUnitsIfPresent(forKey: .obligationRemaining)
        obligationStatus = try container.decodeIfPresent(Int.self, forKey: .obligationStatus)
        idempotencyKey = try container.decodeIfPresent(String.self, forKey: .idempotencyKey)
    }
}

private extension KeyedDecodingContainer {
    /// A status code the client does not know must degrade to "no status", never
    /// to a thrown error: one unrecognised value would otherwise fail the whole
    /// pay result and take the settle flow down with it, which is exactly how
    /// the review token killed this screen. Numeric strings are accepted because
    /// the pair history has carried the code both ways.
    func decodeCashPaymentRequestStatusIfPresent(forKey key: Key) -> CashPaymentRequestStatus? {
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return CashPaymentRequestStatus(rawValue: value)
        }
        if let value = try? decodeIfPresent(String.self, forKey: key),
           let numeric = Int(value.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return CashPaymentRequestStatus(rawValue: numeric)
        }
        return nil
    }

    func decodeFlexibleStringIfPresent(forKey key: Key) throws -> String? {
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return String(value)
        }
        if let value = try? decodeIfPresent(Double.self, forKey: key) {
            return PayPreviewResultDecodeSupport.formattedNumberString(from: value)
        }
        return nil
    }
}

private enum PayPreviewResultDecodeSupport {
    static func formattedNumberString(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 12
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
