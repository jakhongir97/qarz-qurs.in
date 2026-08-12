import Foundation

/// The nearest totals an equal split can legally be recorded at, either side of
/// the one that was typed.
struct EqualSplitCorrection: Equatable {
    /// The largest total below the typed one that divides, when one exists.
    let lowerMinor: Int?
    /// The smallest total above it that divides. Always exists.
    let upperMinor: Int

    /// Whichever of the two is closer to the typed figure — what a one-tap
    /// correction applies. `typedMinor` is the amount the user actually entered.
    func nearestMinor(to typedMinor: Int) -> Int {
        guard let lowerMinor else { return upperMinor }
        return (typedMinor - lowerMinor) <= (upperMinor - typedMinor) ? lowerMinor : upperMinor
    }
}

struct CreateGroupExpenseDraft {
    var title: String = ""
    var amount: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    /// Free-text context, `nullable|string` on `CreateExpenseController.php:140`.
    /// It travels into the acceptance document participants sign
    /// (`BuildObligationAcceptanceDocumentAction.php:172`), whose "Note" line was
    /// blank on every expense this app has ever created because the request
    /// hard-coded `note: nil` and no form offered the field.
    var note: String = ""
    var splitType: SplitType = .equal
    var selectedMemberIds: Set<Int> = []
    var customShareInputs: [Int: String] = [:]
    /// Who actually paid the whole bill. `nil` keeps the backend's implicit
    /// default (the creator); a non-nil id is always one of the participants.
    var paidByUserId: Int? = nil

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amount),
              parsed > 0 else {
            return nil
        }

        return parsed
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customShareInputs.isEmpty
    }

    func participantIds(currentUserId: Int?) -> [Int] {
        var participantIds = selectedMemberIds
        if let currentUserId {
            participantIds.insert(currentUserId)
        }
        return Array(participantIds).sorted()
    }

    /// The smallest amount this draft's currency can express, in storage minor
    /// units (`MoneyCodec.minorStep(for:)`, mirroring `Money::minorStep()`).
    var minorStep: Int {
        MoneyCodec.minorStep(for: currencyCode)
    }

    /// The two totals nearest the typed one that an equal split can actually be
    /// recorded at, or `nil` when the typed total already divides.
    ///
    /// `ExpenseCreationSupport.validateInput:73-80` refuses anything else, and did
    /// so only *after* the Create tap: the button was fully enabled, the preview
    /// promised a per-head figure, and the refusal arrived as a red banner. Because
    /// a soʻm cannot be split further this rejects two thirds of all 3-way splits,
    /// so the honest place for the test is in front of the tap — with the fix
    /// offered as a figure rather than the rule restated.
    func equalSplitCorrection(currentUserId: Int?) -> EqualSplitCorrection? {
        guard splitType == .equal, let amountMinor else { return nil }
        let participants = participantIds(currentUserId: currentUserId)
        guard participants.count > 1 else { return nil }

        let unit = participants.count * max(minorStep, 1)
        let remainder = amountMinor % unit
        guard remainder != 0 else { return nil }

        let lower = amountMinor - remainder
        let upper = lower + unit
        return EqualSplitCorrection(
            // Rounding down is only an offer when something is left to split:
            // every participant still needs one legal unit.
            lowerMinor: lower >= unit ? lower : nil,
            upperMinor: upper
        )
    }

    func customShareTotalsMatch(currentUserId: Int?) -> Bool {
        guard splitType == .custom,
              let amountMinor else {
            return splitType != .custom
        }

        let participants = participantIds(currentUserId: currentUserId)
        guard !participants.isEmpty else { return false }

        let parsedShares = participants.compactMap { participantId in
            customShareInputs[participantId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
        }

        guard parsedShares.count == participants.count else { return false }
        return parsedShares.reduce(0, +) == amountMinor
    }

    func isFormValid(currentUserId: Int?) -> Bool {
        guard !normalizedTitle.isEmpty,
              amountMinor != nil,
              !selectedMemberIds.isEmpty else {
            return false
        }

        // The same divisibility rule the create validator enforces, taken here so
        // the CTA disables instead of accepting a tap it will then refuse.
        guard equalSplitCorrection(currentUserId: currentUserId) == nil else { return false }

        guard splitType == .custom else { return true }

        let participants = participantIds(currentUserId: currentUserId)
        for participantId in participants {
            guard let raw = customShareInputs[participantId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return false
            }
        }

        return customShareTotalsMatch(currentUserId: currentUserId)
    }

    var filteredSelectedShareInputs: [Int: String] {
        selectedMemberIds.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }
    }

    mutating func toggleParticipant(_ participantId: Int) {
        if selectedMemberIds.contains(participantId) {
            selectedMemberIds.remove(participantId)
            customShareInputs.removeValue(forKey: participantId)
            // A dropped participant can't stay the payer.
            if paidByUserId == participantId {
                paidByUserId = nil
            }
        } else {
            selectedMemberIds.insert(participantId)
        }
    }

    func submission(currentUserId: Int?) -> CreateGroupExpenseSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty,
              !selectedMemberIds.isEmpty else {
            return nil
        }

        let participants = participantIds(currentUserId: currentUserId)
        let filteredCustomShares: [Int: String] = participants.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }

        // Every split type, matching the pair draft: the divisibility rule
        // `ExpenseCreationSupport.validateInput:73-80` enforces applies to an equal
        // split too, and this is the last gate before a payload the client would
        // then refuse in front of `isLoading`. The CTA already blocks it, so this
        // only stops the guard from being the weaker of the two.
        guard isFormValid(currentUserId: currentUserId) else {
            return nil
        }

        // Only forward a payer that is actually on the bill; a stale id would be
        // rejected by the backend and silently orphan the balance.
        let resolvedPayer = paidByUserId.flatMap { participants.contains($0) ? $0 : nil }

        return CreateGroupExpenseSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            splitType: splitType,
            participants: participants,
            customSharesByUserId: splitType == .custom ? filteredCustomShares : [Int: String](),
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines),
            note: normalizedNote,
            paidByUserId: resolvedPayer
        )
    }
}

struct CreateGroupExpenseSubmission {
    let title: String
    let amount: String
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let currencyCode: String
    let period: String
    let dueDate: String
    let note: String
    let paidByUserId: Int?
}

struct CreatePairExpenseDraft {
    var title: String = ""
    var amount: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    /// Free-text context, `nullable|string` on
    /// `CreatePairExpenseController.php:35`, carried into the acceptance document
    /// the counterparty signs (`BuildObligationAcceptanceDocumentAction.php:172`).
    /// The request hard-coded `note: nil`, so that line was blank on every pair
    /// expense while the sibling debt sheet has offered the field all along.
    var note: String = ""
    var splitType: SplitType = .equal
    var customShareInputs: [Int: String] = [:]
    /// Who actually paid up front. `nil` means the creator, which is the default
    /// `CreatePairExpenseAction.php:62` applies (`$paidByUserId ??= $actorId`).
    ///
    /// This has to be askable, not assumed. The payer becomes the creditor of
    /// every obligation the expense creates and the creditor named in the signed
    /// acceptance document, and **no endpoint accepts a correction** — there is
    /// no `paid_by_user_id` on update or finalize. So when Bek pays and Aziz
    /// records it, an unasked default silently produces "Bek owes Aziz" and
    /// serves Bek a document naming Aziz as his creditor, permanently.
    var paidByUserId: Int? = nil

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amount),
              parsed > 0 else {
            return nil
        }

        return parsed
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !customShareInputs.isEmpty
    }

    /// The smallest amount this draft's currency can express, in storage minor
    /// units (`MoneyCodec.minorStep(for:)`, mirroring `Money::minorStep()`).
    var minorStep: Int {
        MoneyCodec.minorStep(for: currencyCode)
    }

    /// The two totals nearest the typed one that an equal split can actually be
    /// recorded at, or `nil` when the typed total already divides.
    ///
    /// The same test the group draft runs, against the same validator: a pair
    /// passes both user ids as `participants`, so
    /// `ExpenseCreationSupport.validateInput:73-80` refuses an indivisible total
    /// here too — but only *after* the tap, because this form never checked
    /// divisibility and `ExpensesViewModel.createExpense` refuses before
    /// `isLoading` is ever set. The CTA therefore appeared to do nothing but paint
    /// a red line. UZS `minorStep` is 100, so every odd-soʻm bill (45 001, 33 333)
    /// landed in exactly that dead end.
    func equalSplitCorrection(participantIds: [Int]) -> EqualSplitCorrection? {
        guard splitType == .equal, let amountMinor else { return nil }
        let participantCount = Set(participantIds).count
        guard participantCount > 1 else { return nil }

        let unit = participantCount * max(minorStep, 1)
        let remainder = amountMinor % unit
        guard remainder != 0 else { return nil }

        let lower = amountMinor - remainder
        let upper = lower + unit
        return EqualSplitCorrection(
            // Rounding down is only an offer when something is left to split:
            // every participant still needs one legal unit.
            lowerMinor: lower >= unit ? lower : nil,
            upperMinor: upper
        )
    }

    func customSharesMatchAmount(participantIds: [Int]) -> Bool {
        guard splitType == .custom,
              let amountMinor else {
            return splitType != .custom
        }

        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        guard !uniqueParticipantIds.isEmpty else { return false }

        let shares = uniqueParticipantIds.compactMap { userId in
            customShareInputs[userId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
        }

        guard shares.count == uniqueParticipantIds.count else { return false }
        return shares.reduce(0, +) == amountMinor
    }

    func isFormValid(participantIds: [Int]) -> Bool {
        guard !normalizedTitle.isEmpty,
              amountMinor != nil else {
            return false
        }

        // Both ids arrive from an async pair fetch, and until they do there is
        // nothing to divide by — so the divisibility test below used to be skipped
        // entirely rather than failed, letting an equal-split payload through with
        // no participants at all and producing exactly the sub-unit share the test
        // exists to prevent. A pair is always two people; anything else means the
        // fetch has not landed (or failed), which is not a state to submit from.
        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        guard uniqueParticipantIds.count == 2 else { return false }

        // The same rule the create validator enforces, taken here so the CTA
        // disables instead of accepting a tap it will then refuse.
        guard equalSplitCorrection(participantIds: uniqueParticipantIds) == nil else { return false }

        guard splitType == .custom else { return true }

        for userId in uniqueParticipantIds {
            guard let raw = customShareInputs[userId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return false
            }
        }

        return customSharesMatchAmount(participantIds: uniqueParticipantIds)
    }

    func submission(participantIds: [Int]) -> CreatePairExpenseSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty else {
            return nil
        }

        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        // Every split type now, not just custom: the divisibility rule and the
        // "both participants are known" rule apply to an equal split too, and this
        // is the last gate before a payload the server would take and the client
        // would refuse.
        guard isFormValid(participantIds: uniqueParticipantIds) else {
            return nil
        }

        let filteredCustomShares: [Int: String] = uniqueParticipantIds.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }

        return CreatePairExpenseSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            splitType: splitType,
            participants: uniqueParticipantIds,
            customSharesByUserId: splitType == .custom ? filteredCustomShares : [Int: String](),
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines),
            note: normalizedNote,
            paidByUserId: paidByUserId
        )
    }
}

struct CreatePairExpenseSubmission {
    let title: String
    let amount: String
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let currencyCode: String
    let period: String
    let dueDate: String
    let note: String
    let paidByUserId: Int?
}

// MARK: - §3 Duplicate

/// Duplicate copies the source's WORDS, and an expense whose creator the reader
/// has blocked — or whose text the server refused — carries no words to copy:
/// masking runs at DECODE (`Expense.init(from:)`), so `title`, `note` and
/// `period` already hold the redaction placeholder by the time a seeder reads
/// them. Seeding it would submit the redaction back as the creator's own words:
/// a real expense titled "[Content hidden]", shown to every participant and
/// copied verbatim into the acceptance document they sign.
///
/// An empty field the user must fill, never a prefilled mask. The sentinel is
/// checked beside the placeholder because a server older than the
/// `content_hidden` stamp puts the literal in the field itself.
///
/// The debt twin of this guard is `DuplicatePrefillText` in
/// `CreateDebtSupport.swift`; it is spelled out again here only because that one
/// is file-private.
private enum ExpenseDuplicatePrefillText {
    static func unmasked(_ value: String?) -> String {
        guard let value else { return "" }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if BlockedContentMasking.isSentinel(trimmed) { return "" }
        if trimmed == BlockedContentMasking.placeholder
            .trimmingCharacters(in: .whitespacesAndNewlines) {
            return ""
        }
        return value
    }
}

extension CreateGroupExpenseDraft {
    /// A fresh group-expense draft from an existing expense: terms copy (title,
    /// amount, currency, note, period, split, shares, who-paid), the due date
    /// rebases per `DuplicateDatePolicy`, and nothing auto-submits. Participants
    /// copy by user id minus the duplicating user, who the form always counts as
    /// its own +1; a member who has since left simply fails the roster match in
    /// the picker, visibly.
    static func duplicating(_ expense: Expense, currentUserId: Int?) -> CreateGroupExpenseDraft {
        let participantIds = Set(
            (expense.participants ?? [])
                .map(\.userId)
                .filter { $0 != currentUserId }
        )
        var shareInputs: [Int: String] = [:]
        if expense.splitType == .custom {
            for participant in expense.participants ?? [] {
                shareInputs[participant.userId] = DuplicateDatePolicy.amountInput(
                    fromMinorUnits: participant.shareAmount
                )
            }
        }
        let paidBy: Int? = expense.paidByUserId == currentUserId ? nil : expense.paidByUserId
        return CreateGroupExpenseDraft(
            // Words the reader cannot see are words they cannot vouch for: a
            // masked title/note/period arrives here as the redaction itself and
            // starts empty rather than being signed back as the creator's own.
            title: ExpenseDuplicatePrefillText.unmasked(expense.title),
            amount: DuplicateDatePolicy.amountInput(fromMinorUnits: expense.plannedAmount),
            currencyCode: expense.currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults(),
            period: ExpenseDuplicatePrefillText.unmasked(expense.period),
            dueDate: DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: expense.dueDate,
                sourceCreatedAt: expense.createdAt
            ),
            note: ExpenseDuplicatePrefillText.unmasked(expense.note),
            splitType: expense.splitType ?? .equal,
            selectedMemberIds: participantIds,
            customShareInputs: shareInputs,
            paidByUserId: paidBy
        )
    }
}

extension CreatePairExpenseDraft {
    /// The pair twin. The two participants are implied by the pair itself, so
    /// only terms travel: title, amount, currency, note, period, split type and
    /// custom shares (keyed by user id — the same two people), who-paid, and the
    /// rebased due date.
    static func duplicating(_ expense: Expense, currentUserId: Int?) -> CreatePairExpenseDraft {
        var shareInputs: [Int: String] = [:]
        if expense.splitType == .custom {
            for participant in expense.participants ?? [] {
                shareInputs[participant.userId] = DuplicateDatePolicy.amountInput(
                    fromMinorUnits: participant.shareAmount
                )
            }
        }
        let paidBy: Int? = expense.paidByUserId == currentUserId ? nil : expense.paidByUserId
        return CreatePairExpenseDraft(
            // Never the moderation mask: see `ExpenseDuplicatePrefillText`.
            title: ExpenseDuplicatePrefillText.unmasked(expense.title),
            amount: DuplicateDatePolicy.amountInput(fromMinorUnits: expense.plannedAmount),
            currencyCode: expense.currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults(),
            period: ExpenseDuplicatePrefillText.unmasked(expense.period),
            dueDate: DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: expense.dueDate,
                sourceCreatedAt: expense.createdAt
            ),
            note: ExpenseDuplicatePrefillText.unmasked(expense.note),
            splitType: expense.splitType ?? .equal,
            customShareInputs: shareInputs,
            paidByUserId: paidBy
        )
    }
}
