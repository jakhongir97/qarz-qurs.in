import Foundation

struct CreateGroupDebtDraft: Equatable {
    var title: String = ""
    /// COLLECT_ONLY is the mode that models an ordinary loan or collection: they
    /// pay this amount and the debt closes. REPAY_EXACT additionally opens an
    /// equal obligation back against the *lender* once it is repaid, so it must
    /// be an explicit choice — `mode` is required server-side with no default,
    /// which made this client-side default the value that actually persisted.
    var mode: DebtMode = .collectOnly
    var splitType: SplitType = .equal
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    /// The hero holds the figure a borrower actually knows — the total they
    /// took — and the per-member share is derived from it, never the reverse.
    var totalAmount: String = ""
    var note: String = ""
    var period: String = ""
    var dueDate: String = ""
    /// The group member the participants will owe. `nil` means the form's author,
    /// which is what this form used to hardcode: `creditor_id` was
    /// `appState.currentUser?.id` with no control anywhere, so "Aziz paid for Bek's
    /// share" could only be recorded by Aziz, on his own phone.
    /// `CreateDebtRequest.php:50` takes any existing user and
    /// `CreateDebtAction.assertGroupMember` only asserts group membership, so the
    /// limit was purely this client's.
    var creditorId: Int? = nil
    var selectedMemberIds: Set<Int> = []
    var customAmountInputs: [Int: String] = [:]

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedLenderIds: [Int] {
        Array(selectedMemberIds).sorted()
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !totalAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        creditorId != nil ||
        !selectedMemberIds.isEmpty ||
        !customAmountInputs.isEmpty
    }

    /// The smallest amount this draft's currency can actually express, in storage
    /// minor units (`MoneyCodec.minorStep(for:)`, mirroring `Money::minorStep()`).
    /// Every split figure on this screen is a multiple of it.
    var minorStep: Int {
        MoneyCodec.minorStep(for: currencyCode)
    }

    var totalAmountForRequestMinor: Int? {
        guard !selectedMemberIds.isEmpty else { return nil }

        switch splitType {
        case .equal:
            // Every lender has to end up with at least one *legal* unit of the
            // currency, which is also the floor the create endpoint enforces.
            // One storage minor unit is a UZS tiyin: unpayable in cash and
            // rejected with `422 amount.sub_unit_not_allowed`
            // (`app/Domain/Shared/Support/Money.php:154-171`).
            guard let totalMinor = MoneyCodec.minorUnits(fromMajorString: totalAmount),
                  totalMinor >= selectedMemberIds.count * minorStep else {
                return nil
            }
            // Quantized onto the currency's own unit so every figure derived
            // from it — the per-member split, the submitted total, the
            // remainder test — agrees to the last unit. Under a two-decimal
            // currency `minorStep` is 1 and this is a no-op; under UZS it drops
            // a tiyin the field's `MoneyInput.sanitize` pass already prevents
            // from being typed. Without it `perMemberSplitMinor` could sum to
            // less than the total and the custom submission would fail its own
            // `custom_amounts_total_mismatch` check.
            return (totalMinor / minorStep) * minorStep
        case .custom:
            var total = 0
            for lenderId in selectedLenderIds {
                guard let raw = customAmountInputs[lenderId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return nil
                }
                total += parsed
            }
            return total > 0 ? total : nil
        }
    }

    /// The hero's read-only face in custom split: grouped digits only, because
    /// the field renders the currency word as its own trailing unit.
    var totalAmountDigitsText: String {
        guard let amountMinor = totalAmountForRequestMinor else { return "0" }
        return PayFlowAmountFormatting.grouped(MoneyCodec.inputString(fromMinorUnits: amountMinor))
    }

    /// Even split of the total across lenders, the remainder spread one *legal*
    /// unit at a time — the same rule the custom path already uses — so a total
    /// that does not divide evenly still produces amounts the currency can
    /// express. Under UZS that is whole soʻm; the previous version divided raw
    /// minor units and previewed tiyin the server would refuse.
    var perMemberSplitMinor: [Int: Int] {
        guard splitType == .equal, let totalMinor = totalAmountForRequestMinor else { return [:] }
        return DebtCreationSupport.distributeAmount(
            totalMinor,
            across: selectedLenderIds,
            minorStep: minorStep
        )
    }

    /// Whether an equal split of this total lands on identical shares.
    ///
    /// The EQUAL wire shape carries a single `per_member_amount` for everybody
    /// and explicitly *prohibits* `participants.*.planned_amount`
    /// (`app/Http/Requests/Api/Debts/CreateDebtRequest.php:60-74`), so a total
    /// that does not divide into identical legal shares has no EQUAL
    /// representation at all — the differing shares can only travel as CUSTOM
    /// planned amounts.
    var equalSplitHasRemainder: Bool {
        guard splitType == .equal, !selectedLenderIds.isEmpty else { return false }
        guard let totalMinor = totalAmountForRequestMinor else { return false }
        return totalMinor % (selectedLenderIds.count * minorStep) != 0
    }

    /// Stated on the form whenever the chosen Equal split cannot be recorded as
    /// one, so the split type on the finished debt is never a surprise.
    ///
    /// The re-shaping used to happen silently inside `submission()`, and the
    /// created record then reported a split type the creator never picked. It is
    /// now said out loud, right under the per-member range that already shows the
    /// shares differing, *before* the submit rather than after it.
    var equalSplitRemainderNotice: String? {
        // Not `equal_split_divide_evenly` — that string is a submit-time REFUSAL
        // ("total must divide evenly"), and this is a neutral notice on a form that
        // is about to succeed. Borrowing it read as an error the user could not act
        // on. It stays correct where it is actually a failure, in DebtDomainSupport.
        equalSplitHasRemainder ? "equal_split_recorded_as_custom".localized : nil
    }

    /// What each lender ends up owed, shown as a range when the total cannot be
    /// divided to the minor unit.
    var perMemberAmountPreviewText: String? {
        let shares = perMemberSplitMinor.values
        guard let lowest = shares.min(), let highest = shares.max() else { return nil }

        let lowestText = MoneyCodec.currencyString(fromMinorUnits: lowest, code: currencyCode)
        let highestText = MoneyCodec.currencyString(fromMinorUnits: highest, code: currencyCode)
        // A sub-display remainder (UZS hides tiyin) must not render as a range
        // between two identical figures.
        guard lowestText != highestText else { return lowestText }

        return String(format: "amount_range".localized, lowestText, highestText)
    }

    var isFormValid: Bool {
        !normalizedTitle.isEmpty &&
        !selectedMemberIds.isEmpty &&
        totalAmountForRequestMinor != nil
    }

    var filteredCustomAmountsByLenderId: [Int: String] {
        guard splitType == .custom else { return [:] }

        return selectedLenderIds.reduce(into: [:]) { partialResult, lenderId in
            guard let raw = customAmountInputs[lenderId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[lenderId] = cleaned
        }
    }

    mutating func toggleLender(_ lenderId: Int) {
        if selectedMemberIds.contains(lenderId) {
            selectedMemberIds.remove(lenderId)
            customAmountInputs.removeValue(forKey: lenderId)
        } else {
            selectedMemberIds.insert(lenderId)
        }
    }

    /// Names the creditor and drops them from the participant list in one step.
    ///
    /// A creditor who is also a participant is not a debt the server will write:
    /// `validateGroupInput` filters them out of `lenderIds` and refuses the empty
    /// remainder, and the create endpoint answers `debt.creditor_in_participants`.
    /// Clearing the selection here means the picker can never build that request.
    mutating func setCreditor(_ newCreditorId: Int?) {
        creditorId = newCreditorId
        guard let newCreditorId, selectedMemberIds.contains(newCreditorId) else { return }
        selectedMemberIds.remove(newCreditorId)
        customAmountInputs.removeValue(forKey: newCreditorId)
    }

    func submission(creditorId: Int) -> CreateGroupDebtSubmission? {
        guard let totalMinor = totalAmountForRequestMinor,
              !normalizedTitle.isEmpty,
              !selectedLenderIds.isEmpty else {
            return nil
        }

        // An Equal split whose total does not divide into identical legal shares
        // has no EQUAL representation on the wire: `CreateDebtRequest.php:60-74`
        // sends one `per_member_amount` for everybody and marks
        // `participants.*.planned_amount` as `prohibited` under EQUAL. So the
        // differing shares can only travel as explicit per-lender planned
        // amounts — the CUSTOM shape — and the record will read "Custom Split".
        //
        // That is no longer done behind the creator's back: `equalSplitRemainderNotice`
        // states it on the form, beside the per-member range that already shows
        // the shares differing, so the reshaping is visible before submit. The
        // divisibility test itself is now taken in legal units rather than raw
        // storage minor units, so under UZS (and every other zero-decimal
        // currency) it only fires when whole soʻm genuinely cannot be split
        // evenly — not on every total that is not a multiple of the lender count
        // in tiyin, which was two totals in three.
        let resolvedSplitType: SplitType = equalSplitHasRemainder ? .custom : splitType
        let resolvedCustomAmounts: [Int: String] = equalSplitHasRemainder
            ? perMemberSplitMinor.mapValues { MoneyCodec.decimalString(fromMinorUnits: $0) }
            : filteredCustomAmountsByLenderId

        return CreateGroupDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: totalMinor),
            creditorId: creditorId,
            lenderIds: selectedLenderIds.filter { $0 != creditorId },
            mode: mode,
            splitType: resolvedSplitType,
            customAmountsByLenderId: resolvedCustomAmounts,
            note: normalizedNote,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreateGroupDebtSubmission {
    let title: String
    let amount: String
    /// The user the participants owe. Chosen on the form: the group shape has no
    /// direction field, so the creditor is the whole statement of who is owed.
    let creditorId: Int
    let lenderIds: [Int]
    let mode: DebtMode
    let splitType: SplitType
    let customAmountsByLenderId: [Int: String]
    let note: String
    let currencyCode: String
    let period: String
    let dueDate: String
}

struct CreatePairDebtDraft {
    var title: String = ""
    var amount: String = ""
    var note: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    /// Matches the server's own default for an omitted `direction`, so an
    /// untouched form can never persist the opposite of what it displays.
    var direction: DebtDirection = .theyOweMe
    /// Independent of `direction` — the settlement rule, not who owes whom.
    /// Defaults to COLLECT_ONLY for the same reason as the group draft:
    /// REPAY_EXACT's reverse leg must be opted into, not inherited.
    var mode: DebtMode = .collectOnly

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

    var isFormValid: Bool {
        !normalizedTitle.isEmpty && amountMinor != nil
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !normalizedNote.isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func submission() -> CreatePairDebtSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty else {
            return nil
        }

        return CreatePairDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            direction: direction,
            mode: mode,
            note: normalizedNote,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreatePairDebtSubmission {
    let title: String
    let amount: String
    let direction: DebtDirection
    let mode: DebtMode
    /// Carried into the acceptance document the counterparty signs — it has a
    /// "Note" line that was blank on every debt this app has ever created,
    /// because no call site passed one.
    let note: String
    let currencyCode: String
    let period: String
    let dueDate: String
}
