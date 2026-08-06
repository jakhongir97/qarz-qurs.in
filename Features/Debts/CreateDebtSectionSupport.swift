import Foundation

struct CreateDebtLenderPresentation: Equatable {
    let displayName: String
}

/// Field caps the create endpoints enforce, mirrored client-side so a finished
/// form is never refused for a length the screen never mentioned.
///
/// It outgrew its name: every composer in the app reads these, because the caps
/// are the server's and identical across debts, expenses, bundles, groups and
/// the cash-loan sheets. Keeping one definition is worth more than a tidier
/// namespace name — five copies of "2000" is how the note field ended up capped
/// on one screen and unbounded on six.
///
/// `note` used to carry no cap here, and the comment that said so
/// (`nullable|string`, no ceiling) is why five composers still shipped with no
/// clamp at all. It is now `max:2000` on every create route — group debt
/// (`CreateDebtRequest.php:47`), pair debt (`CreatePairDebtController.php:51`),
/// group expense (`CreateExpenseController.php:151`), pair expense
/// (`CreatePairExpenseController.php:38`), bundle
/// (`CreateExpenseBundleController.php:32`), borrow request
/// (`CreatePairBorrowRequestController.php:43`) and cash-loan review
/// (`CreatePairCashLoanReviewController.php:61`) — so an uncapped multiline
/// field is a 422 waiting on a form the user has already finished.
enum CreateDebtFieldLimits {
    /// `max:255` on every route that takes a title.
    static let title = 255
    /// `max:255` (`CreateDebtRequest.php:48`).
    static let period = 255
    /// `max:2000` (handoff §0.3: "`note` is now capped at 2000 characters on
    /// every create endpoint. It was previously unbounded.").
    static let note = 2000
    /// The cash-loan free-text `reason` on dispute, withdraw, decline and
    /// cancel: `max:1000` (`DisputeCashHandoverController.php:38`,
    /// `WithdrawCashHandoverController.php:44`,
    /// `DeclineBorrowRequestController.php:26`,
    /// `CancelBorrowRequestController.php:26`).
    static let reason = 1000
    /// The cash-PAYMENT-request free-text `reason` on dispute and cancel:
    /// `max:255`. A different endpoint family from `reason` above and a different
    /// ceiling, so it gets its own constant rather than sharing one — handoff
    /// §13.8.1 row 2 is also the only free-text field in the app the server does
    /// not screen, which makes silently over-running its cap the worse failure.
    static let cashPaymentRequestReason = 255
    /// A group name is `max:120`, not 255
    /// (`app/Http/Requests/Api/Groups/CreateGroupRequest.php:20`).
    static let groupTitle = 120
    /// A group's `description` is the same 2000 as a `note`
    /// (`CreateGroupRequest.php:21`) — the wire key differs, the ceiling does not.
    static var groupDescription: Int { note }
}

/// The one clamp every composer uses.
///
/// Both halves of it were duplicated: `CreateDebtDraftField` and
/// `CreatePairDebtView.pairDraftField` carried character-for-character copies of
/// the clamped binding and the counter, while `CreateExpenseDraftField`,
/// `CreatePairExpenseView.pairDraftField` and the bundle/group forms carried no
/// clamp at all. One namespace, so the counting rule can only be decided once.
enum ComposerTextClamp {
    /// The counter appears over the last stretch before the cap. A counter on a
    /// five-character title is chrome; it earns its place only as the ceiling
    /// comes into view. 55 reproduces the 200/255 beat the title field has
    /// always used, and generalises it to a 120-character group name and a
    /// 2000-character note without inventing a second threshold.
    static let counterTailLength = 55

    /// What Laravel's `max:` actually counts.
    ///
    /// `Str::length` is `mb_strlen` on UTF-8, i.e. **code points**, and Swift's
    /// `unicodeScalars.count` is the same number. `String.count` is grapheme
    /// clusters, which agrees for Latin and Cyrillic prose and does not for
    /// emoji — "👨‍👩‍👧" is one Character and eight scalars. A 2000-character
    /// note is exactly the field where that difference shows up, so a
    /// `.prefix(2000)` clamp would pass the client and still 422.
    static func length(of value: String) -> Int {
        value.unicodeScalars.count
    }

    /// Cuts to the server's budget, dropping whole Characters and never
    /// scalars, so a flag or a ZWJ sequence cannot be truncated into a fragment
    /// (the same rule `EditNameView.clampedDisplayName` applies to a name).
    static func clamped(_ value: String, to limit: Int) -> String {
        guard length(of: value) > limit else { return value }
        var clamped = value
        while length(of: clamped) > limit, !clamped.isEmpty {
            clamped.removeLast()
        }
        return clamped
    }

    /// "1987/2000", or nil while the cap is still far away or absent.
    static func counterText(for value: String, limit: Int?) -> String? {
        guard let limit else { return nil }
        let used = length(of: value)
        guard used >= max(0, limit - counterTailLength) else { return nil }
        return "\(used)/\(limit)"
    }
}

/// What a composer says about the *content* of one free-text field.
///
/// Two sources, two registers. The client's own wordlist is a guess and says so;
/// the server's refusal is the verdict. Neither ever names the term that
/// matched — echoing it back is a slur amplifier and a probe oracle for mapping
/// the list, which is why the server does not send it either (handoff §13.8.2).
enum ComposerContentNotice: Equatable {
    /// `ObjectionableTextScreening` matched. **Advisory only.** Handoff §13.8.2:
    /// "A false positive here is worse than a miss… never block submission on
    /// the client check alone." So this warns and the CTA stays enabled.
    case advisory
    /// The server refused *this* field with
    /// `errors.<field>[0] == "moderation.objectionable_content"`.
    case refused

    var message: String {
        switch self {
        case .advisory: return "moderation_field_advisory".localized
        case .refused: return "moderation_field_refused".localized
        }
    }
}

/// Resolves the notice for one field, and names the wire keys the server and the
/// form have to agree on.
enum ComposerContentCheck {
    /// The server's own diction for each screened field, so a refusal keyed on
    /// `errors.note` lands under the Note control and nowhere else. These are
    /// wire keys and never reach the UI as text.
    enum Field {
        static let title = "title"
        static let note = "note"
        static let period = "period"
        static let description = "description"
        static let reason = "reason"
    }

    /// The server's verdict outranks the client's guess: once a field has been
    /// refused there is nothing advisory left to say about it.
    ///
    /// `refusedFields` comes from `ErrorMessageResolver.objectionableFields(in:)`,
    /// which reads `errors.<field>[0]` — there is no top-level code for this
    /// refusal, so a form with both a title and a note can only say *which* one
    /// was rejected by going through the field map.
    static func notice(
        for text: String,
        field: String,
        refusedFields: Set<String>
    ) -> ComposerContentNotice? {
        if refusedFields.contains(field) { return .refused }
        return ObjectionableTextScreening.isObjectionable(text) ? .advisory : nil
    }
}

enum CreateDebtSectionSupport {
    static func lenderPresentation(for member: GroupMember) -> CreateDebtLenderPresentation {
        let displayName = member.resolvedFullName
            ?? "member".localized

        return CreateDebtLenderPresentation(displayName: displayName)
    }

    static func lenderNamesById(from members: [GroupMember]) -> [Int: String] {
        Dictionary(
            uniqueKeysWithValues: members.map { member in
                (member.userId, lenderPresentation(for: member).displayName)
            }
        )
    }

    /// Short, name-based summary of who must accept the debt. Returns the
    /// joined names for one or two lenders; nil for none or 3+ so callers can
    /// fall back to a generic plural phrase instead of clumsy count grammar.
    static func acceptanceNamesSummary(
        selectedMemberIds: Set<Int>,
        lenderNamesById: [Int: String]
    ) -> String? {
        let names = selectedMemberIds.sorted().compactMap { lenderNamesById[$0] }
        guard !names.isEmpty, names.count <= 2 else { return nil }
        return names.joined(separator: ", ")
    }

    /// The custom-split rows that still carry no usable figure, in the same order
    /// the section renders them.
    ///
    /// The parse is deliberately the one `CreateGroupDebtDraft.totalAmountForRequestMinor`
    /// uses, so "which rows are missing" can never disagree with "why the CTA is
    /// disabled": under `.custom` the Total hero is read-only, and the disabled
    /// caption used to point at it ("Enter an amount to continue") while the empty
    /// field was a participant row further down.
    static func missingCustomAmountLenderIds(
        lenderIds: [Int],
        customAmountInputs: [Int: String]
    ) -> [Int] {
        lenderIds.filter { lenderId in
            guard let raw = customAmountInputs[lenderId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return true
            }
            return false
        }
    }

    /// Up to two names, then "+N" — the same grammar the lender picker's own
    /// summary uses, so one list never reads two ways on one screen.
    static func namesSummary(_ names: [String]) -> String? {
        guard !names.isEmpty else { return nil }
        guard names.count > 2 else { return names.joined(separator: ", ") }
        return String(
            format: "names_plus_more".localized,
            names.prefix(2).joined(separator: ", "),
            names.count - 2
        )
    }
}
