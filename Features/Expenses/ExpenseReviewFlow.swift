import Foundation

/// One create body, in the shape both expense forms already produce.
///
/// The group and pair drafts build different submission structs — one calls the
/// total `planned_amount` and the other `amount` — but the *fields* are the
/// same, and the review flow needs them in one shape so it can mint a document,
/// re-mint it, and post the create without knowing which screen it is standing
/// on.
struct ExpenseSubmissionFields: Equatable {
    var title: String
    var amount: String
    var splitType: SplitType
    var participants: [Int]
    var customSharesByUserId: [Int: String]
    var bundleId: Int?
    var currencyCode: String
    var period: String
    var dueDate: String
    var note: String
    var paidByUserId: Int?

    init(
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String],
        bundleId: Int? = nil,
        currencyCode: String,
        period: String,
        dueDate: String,
        note: String,
        paidByUserId: Int?
    ) {
        self.title = title
        self.amount = amount
        self.splitType = splitType
        self.participants = participants
        self.customSharesByUserId = customSharesByUserId
        self.bundleId = bundleId
        self.currencyCode = currencyCode
        self.period = period
        self.dueDate = dueDate
        self.note = note
        self.paidByUserId = paidByUserId
    }
}

/// What happened when the user tapped Create.
///
/// There is no third outcome any more. A `createdWithoutReview` case existed
/// while `/expenses/review` was undeployed: a bare 404/405 fell through to an
/// unreviewed, unsigned create. Both routes are live (§0.0.2b; probed
/// 2026-08-13, `POST /pairs/1/expenses/review` answers 401), so that branch
/// could only ever fire on a genuine fault — and it wrote an expense with no
/// document, no `content_hash` and no signature immediately after the user
/// tapped a button labelled "review the terms". Either the terms are on screen
/// or nothing happened.
enum ExpenseReviewStart: Equatable {
    /// The terms sheet is up and nothing has been written. The expense is
    /// created when the user agrees.
    case presentedTerms
    case failed
}

/// The §0.0.2b flow: mint terms, show them, and create only once they are
/// signed.
///
/// Owns the token rather than the sheet does, because the token has to survive
/// the sheet: a dropped connection mid-create leaves a perfectly good review
/// that must be retried with the SAME token — re-minting would put a second
/// unredeemed review behind the 20/minute throttle and, worse, would ask the
/// user to agree twice to one expense.
@MainActor
final class ExpenseReviewFlow: ObservableObject {
    @Published private(set) var pending: PendingExpenseReview?
    /// The body the live review was minted from.
    ///
    /// The create MUST repeat it rather than re-derive it from the form: a
    /// `expense_bundle.not_editable` recovery re-reviews *without* `bundle_id`,
    /// and a create that then sent the bundle back would earn the same 409 for
    /// ever. More generally, the reviewed body and the created body have to be
    /// one value — that equality is what the signature is a signature *of*.
    @Published private(set) var reviewedFields: ExpenseSubmissionFields?
    @Published var isPresentingTerms = false
    @Published private(set) var isCommitting = false

    /// Set when a review-lifecycle refusal was recovered from silently, so the
    /// screen can say why a second terms sheet just appeared. Nil the rest of
    /// the time — the recovery is meant to be invisible, not narrated.
    @Published private(set) var reminted = false

    /// Any change to the draft invalidates the minted token: the document the
    /// server hashed describes the OLD figures, and `accepted_document_hash` is
    /// checked against exactly that text.
    func invalidate() {
        guard pending != nil || isPresentingTerms else { return }
        pending = nil
        reviewedFields = nil
        isPresentingTerms = false
        reminted = false
    }

    /// Step 1 → step 2. Re-uses a live token rather than minting a second one.
    func presentTerms(
        viewModel: ExpensesViewModel,
        fields: ExpenseSubmissionFields
    ) async -> ExpenseReviewStart {
        reminted = false

        if let live = pending, !live.isExpired() {
            isPresentingTerms = true
            return .presentedTerms
        }

        pending = nil
        guard let response = await mint(viewModel: viewModel, fields: fields) else {
            // Every mint failure ends here, with nothing written. `reviewExpense`
            // has already set the sentence — a 429's wait, a refused title with
            // its `objectionableFields` — so this must not overwrite it; the one
            // failure with no sentence worth reading is the misroute, where the
            // resolver has only a bare 404/405 to work from.
            if isMisroutedReview(viewModel.errorPayload) {
                viewModel.setReviewError("expense_review_unavailable".localized)
            }
            return .failed
        }

        guard let minted = PendingExpenseReview(response: response) else {
            // A review with no document is nothing to sign, and posting a hash of
            // app-rendered copy is the one thing this flow must never do.
            viewModel.setReviewError("expense_review_unavailable".localized)
            return .failed
        }

        pending = minted
        reviewedFields = fields
        isPresentingTerms = true
        return .presentedTerms
    }

    /// Step 2: create the expense against the signed terms.
    ///
    /// - Returns: true when the expense exists. False covers both a real failure
    ///   and a silent re-mint, in which case the sheet is still up showing fresh
    ///   terms and `reminted` is set.
    /// - Parameter acceptedDocumentHash: the hash the SHEET handed back, off the
    ///   document it actually rendered. Taken as an argument rather than read
    ///   from `pending` so the value that is signed is the value that was on
    ///   screen — the rule every acceptance in this app follows.
    func commit(
        viewModel: ExpensesViewModel,
        acceptedDocumentHash: String
    ) async -> Bool {
        guard let review = pending, let fields = reviewedFields else { return false }

        isCommitting = true
        defer { isCommitting = false }

        // The reviewed terms win server-side, but the body must still be a valid
        // create body — and it must be the body that WAS reviewed, or the
        // signature would describe a split the client did not send.
        if await viewModel.createExpense(
            fields: fields,
            review: review.commitment(acceptedDocumentHash: acceptedDocumentHash)
        ) {
            pending = nil
            reviewedFields = nil
            isPresentingTerms = false
            // Sits inside the success block, so a silent re-mint (which returns
            // false below with `reminted` set) never counts as a completed loop.
            ReviewPromptCoordinator.shared.noteCompletedLoop(.expenseReviewCompleted)
            return true
        }

        let recovery = ExpenseReviewRecovery.from(errorCode: viewModel.errorPayload?.code)
        switch recovery {
        case .remint, .remintWithoutBundle:
            // `not_editable` means the bundle closed underneath the review, so
            // the retry drops it; the other two mean the token is simply dead.
            // Nothing was written in either case and the terms have not changed,
            // so this is re-minted rather than reported.
            var body = fields
            if recovery == .remintWithoutBundle {
                body.bundleId = nil
            }
            viewModel.clearReviewError()
            // The OLD review is deliberately still in `pending` across this
            // await. The sheet's content is `if let pending`, so clearing it
            // first blanked the whole sheet — no title, no Cancel, no countdown
            // — for the length of a network round trip, on a screen the user is
            // in the middle of signing.
            guard let response = await mint(viewModel: viewModel, fields: body),
                  let minted = PendingExpenseReview(response: response) else {
                pending = nil
                reviewedFields = nil
                isPresentingTerms = false
                return false
            }
            pending = minted
            // The body the NEW document describes — which is `body`, not the
            // form's own fields, when the bundle was just dropped.
            reviewedFields = body
            reminted = true
            isPresentingTerms = true
            return false

        case .surface, .throttled, .none:
            // A hash the server never issued is a client bug, and a throttle is
            // a wait — neither is fixed by looping, so both surface as they are.
            //
            // The sheet comes DOWN for them. `errorMessage` is rendered by the
            // form underneath, so leaving the sheet up hid the only explanation
            // the user was going to get — and the caller reads "still
            // presenting" as proof of a silent re-mint, so a hard failure was
            // reported with the gentle haptic that means "look, fresh terms".
            // The cash-loan twin dismisses its document step for the same
            // reason (`CashLoanRecordSheet.commit`).
            isPresentingTerms = false
            return false
        }
    }

    private func mint(
        viewModel: ExpensesViewModel,
        fields: ExpenseSubmissionFields
    ) async -> ExpenseReviewResponse? {
        await viewModel.reviewExpense(fields: fields)
    }

    /// Whether the failure is about the ROUTE rather than about the token — a
    /// 404/405 carrying no review-lifecycle code.
    ///
    /// It decides wording only. The route is deployed, so this is a misroute (a
    /// stale base URL, a proxy answering for it), and the resolver has nothing
    /// but the status to go on: "not found" tells the creator nothing about an
    /// expense they have not created. An `expense.review_*` 404 is excluded —
    /// that is a live route answering about a dead token, and `commit`'s
    /// recovery already has words for it.
    private func isMisroutedReview(_ payload: APIErrorPayload?) -> Bool {
        guard let payload, payload.status == 404 || payload.status == 405 else { return false }
        return ExpenseReviewRecovery.from(errorCode: payload.code) == nil
    }
}

extension ExpensesViewModel {
    /// The review call, taking the fields as one value.
    func reviewExpense(fields: ExpenseSubmissionFields) async -> ExpenseReviewResponse? {
        await reviewExpense(
            title: fields.title,
            amount: fields.amount,
            splitType: fields.splitType,
            participants: fields.participants,
            customSharesByUserId: fields.customSharesByUserId,
            bundleId: fields.bundleId,
            currencyCode: fields.currencyCode,
            period: fields.period.isEmpty ? nil : fields.period,
            dueDate: fields.dueDate.isEmpty ? nil : fields.dueDate,
            note: fields.note.isEmpty ? nil : fields.note,
            paidByUserId: fields.paidByUserId
        )
    }

    /// The create call, taking the same fields — so the reviewed body and the
    /// created body are assembled from one value and cannot drift.
    func createExpense(
        fields: ExpenseSubmissionFields,
        review: ExpenseReviewCommitment? = nil
    ) async -> Bool {
        await createExpense(
            title: fields.title,
            amount: fields.amount,
            splitType: fields.splitType,
            participants: fields.participants,
            customSharesByUserId: fields.customSharesByUserId,
            bundleId: fields.bundleId,
            currencyCode: fields.currencyCode,
            period: fields.period.isEmpty ? nil : fields.period,
            dueDate: fields.dueDate.isEmpty ? nil : fields.dueDate,
            note: fields.note.isEmpty ? nil : fields.note,
            paidByUserId: fields.paidByUserId,
            review: review
        )
    }
}
