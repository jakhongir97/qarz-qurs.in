import SwiftUI

struct CreateExpenseFormSection: View {
    @Binding var draft: CreateGroupExpenseDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    /// Wire field names the server's content filter refused on the last submit.
    /// The refusal only ever arrives inside `errors.<field>[0]`, so a card with a
    /// title and a period can only name the guilty one by keying off the map.
    var refusedContentFields: Set<String> = []
    var focusedField: FocusState<CreateExpenseView.FocusField?>.Binding
    @State private var showsOptions = false

    private func contentNotice(for text: String, field: String) -> ComposerContentNotice? {
        ComposerContentCheck.notice(for: text, field: field, refusedFields: refusedContentFields)
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            CreateExpenseDraftField(
                title: "title".localized,
                placeholder: "placeholder_dinner".localized,
                text: $draft.title,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField,
                isTitleField: true,
                // `max:255` (`CreateExpenseController.php:150`). The sibling debt
                // form has clamped this since it was written; this one never did.
                characterLimit: CreateDebtFieldLimits.title,
                contentNotice: contentNotice(
                    for: draft.title,
                    field: ComposerContentCheck.Field.title
                )
            )

            CreateExpenseDraftField(
                title: String(format: "planned_amount_format".localized, draft.currencyCode),
                placeholder: "0",
                text: $draft.amount,
                currencyCode: draft.currencyCode,
                palette: palette,
                keyboard: .decimalPad,
                showCurrency: true,
                focusedField: focusedField,
                focusCase: .amount
            )

            // How the amount is split is a core decision, not a secondary
            // option — keep the Equal/Custom picker always visible, directly
            // above the participants/custom-shares area it controls.
            CreateExpenseSplitPicker(
                selection: $draft.splitType,
                palette: palette
            )

            DisclosureGroup(isExpanded: $showsOptions) {
                VStack(spacing: AppSpacing.large) {
                    CreateExpenseCurrencyPicker(
                        selection: $draft.currencyCode,
                        options: currencyOptions,
                        palette: palette
                    )

                    // Period and Due date are adjacent optional fields that both
                    // end up as separate labelled lines on the document; the
                    // "April 2026" placeholder read as a date and made them look
                    // interchangeable, so the example is now plainly a duration.
                    CreateExpenseDraftField(
                        title: "label_period".localized,
                        placeholder: "placeholder_duration_months".localized,
                        text: $draft.period,
                        currencyCode: draft.currencyCode,
                        palette: palette,
                        focusedField: focusedField,
                        caption: "caption_period_hint".localized,
                        characterLimit: CreateDebtFieldLimits.period,
                        contentNotice: contentNotice(
                            for: draft.period,
                            field: ComposerContentCheck.Field.period
                        )
                    )

                    AppDueDateField(
                        title: "label_due_date".localized,
                        isoDate: $draft.dueDate,
                        titleColor: palette.textSecondary,
                        caption: "caption_due_date_hint".localized
                    )
                }
                .padding(.top, AppSpacing.large)
            } label: {
                Label("label_more_options".localized, systemImage: "slider.horizontal.3")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .tint(AppColors.primary)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
    }
}

struct CreateExpenseParticipantsSection: View {
    let selectableMembers: [GroupMember]
    let selectedMemberIds: Set<Int>
    let isLoadingMembers: Bool
    let membersLoadError: String?
    /// The typed failure `membersLoadError` was resolved from, when the caller has
    /// it. Contract §1 keys the recovery affordance off the HTTP status, so this
    /// is what drops Retry on a 403 and turns a 429 into the server's own wait.
    var membersLoadErrorPayload: APIErrorPayload? = nil
    let memberNamesById: [Int: String]
    var perPersonShareText: String? = nil
    /// Set only for an equal split that doesn't divide cleanly — names the
    /// leftover unit and that it lands on one share, so no soʻm silently
    /// vanishes into integer division.
    var splitRemainderText: String? = nil
    /// Set instead of `perPersonShareText` when the total cannot be split evenly.
    /// The preview used to promise a figure the form would then refuse; it states
    /// the refusal in its place, before the Create tap rather than after it.
    var equalSplitRefusalText: String? = nil
    var equalSplitRoundActionTitle: String? = nil
    var onRoundTotal: (() -> Void)? = nil
    /// Payer picker plumbing. When there is more than one participant the
    /// creator can name who fronted the whole bill (defaults to "you").
    var participantIds: [Int] = []
    var participantNamesById: [Int: String] = [:]
    var currentUserId: Int? = nil
    var paidByUserId: Binding<Int?>? = nil
    let palette: ChatPalette
    var onRetryLoadMembers: (() -> Void)? = nil
    let onToggle: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "participants".localized)

            CreateExpenseMemberToggleRow(
                name: "you".localized,
                subtitle: "always_included".localized,
                isSelected: true,
                isLocked: true
            )

            if isLoadingMembers && selectableMembers.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading_members".localized)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 4)
            } else if selectableMembers.isEmpty {
                Text("no_members_available".localized)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(selectableMembers) { member in
                    let presentation = CreateExpenseSectionSupport.memberPresentation(for: member)

                    // A real Button: full-row hit area plus VoiceOver
                    // button/selected semantics, unlike a bare tap gesture.
                    Button {
                        onToggle(member.userId)
                    } label: {
                        CreateExpenseMemberToggleRow(
                            name: memberNamesById[member.userId] ?? presentation.displayName,
                            subtitle: member.role.title,
                            isSelected: selectedMemberIds.contains(member.userId),
                            isLocked: false
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(
                        selectedMemberIds.contains(member.userId) ? [.isSelected] : []
                    )
                }
            }

            // Who fronted the money decides who owes whom, so let the creator
            // name the payer among the participants rather than assuming it was
            // them. Only meaningful once someone besides "you" is on the bill.
            if let paidByUserId, !selectedMemberIds.isEmpty, participantIds.count > 1 {
                Divider()
                CreateExpensePayerPicker(
                    participantIds: participantIds,
                    participantNamesById: participantNamesById,
                    currentUserId: currentUserId,
                    paidByUserId: paidByUserId,
                    palette: palette
                )
            }

            // The split is the whole point of an expense — say what each
            // person pays before the user commits.
            if let perPersonShareText {
                Divider()
                Label(perPersonShareText, systemImage: "person.2.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // The per-head share recomputes as members are toggled on
                    // and off; roll the figure instead of hard-cutting it.
                    .numericMoney(perPersonShareText)

                // Integer division can't split every sum evenly; disclose the
                // stray unit and that one share carries it.
                if let splitRemainderText {
                    Text(splitRemainderText)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .numericMoney(splitRemainderText)
                }
            }

            // The total does not divide, so there is no per-head figure to show.
            // Say so here — where the preview would have been — and offer the
            // nearest legal total as one tap rather than leaving the user to work
            // it out from a red banner after the fact.
            if let equalSplitRefusalText {
                Divider()
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Label(equalSplitRefusalText, systemImage: "exclamationmark.circle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let equalSplitRoundActionTitle, let onRoundTotal {
                        Button(action: onRoundTotal) {
                            Text(equalSplitRoundActionTitle)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AppColors.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .frame(minHeight: AppIconSize.medium)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let membersLoadError {
                AppErrorBanner(
                    message: membersLoadError,
                    onRetry: onRetryLoadMembers,
                    serverError: membersLoadErrorPayload
                )
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        // Adding or dropping a participant reshapes who owes money — a light
        // selection tick confirms the toggle registered.
        .expenseSelectionFeedback(selectedMemberIds)
    }
}

struct CreateExpenseCustomSharesSection: View {
    let participantIds: [Int]
    let participantNamesById: [Int: String]
    @Binding var customShareInputs: [Int: String]
    let amountText: String
    var currencyCode: String = "UZS"
    let totalsMatch: Bool
    let palette: ChatPalette

    private var totalMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amountText), parsed > 0 else {
            return nil
        }
        return parsed
    }

    private var allocatedMinor: Int {
        participantIds
            .compactMap { participantId in
                customShareInputs[participantId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
            }
            .reduce(0, +)
    }

    // Live running total so the user never has to sum shares in their head
    // and only learn about a mismatch from the red error after the fact.
    private var allocationSummaryText: String? {
        guard let totalMinor else { return nil }
        return String(
            format: "split_allocated_of_total".localized,
            MoneyCodec.currencyString(fromMinorUnits: allocatedMinor, code: currencyCode),
            MoneyCodec.currencyString(fromMinorUnits: totalMinor, code: currencyCode)
        )
    }

    /// Fills every row from the same arithmetic the server and the pair path
    /// already use, so `totalsMatch` passes by construction.
    ///
    /// Custom was the only escape from an indivisible equal split, and it left the
    /// long division to the user: 100 000 across three people is 33 334 + 33 333 +
    /// 33 333, and the CTA stayed dead until they found it themselves.
    private func fillSharesEvenly() {
        guard let totalMinor else { return }
        let shares = ExpenseCreationSupport.distributeAmount(
            totalMinor,
            across: participantIds,
            minorStep: MoneyCodec.minorStep(for: currencyCode)
        )
        for (participantId, shareMinor) in shares {
            customShareInputs[participantId] = MoneyInput.normalizedForDisplay(
                MoneyCodec.inputString(fromMinorUnits: shareMinor),
                currencyCode: currencyCode
            )
        }
        AppHaptics.selection()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // A bold section title and an action label cannot share one line once
            // the text is large: the header wrapped into a two-word tower while
            // "Split evenly" truncated into a verb nobody could read. Same
            // width-driven fallback the share rows below already use — and
            // deliberately not a priority contest, because neither of the two is
            // the one that must always win.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                    sectionHeader

                    Spacer(minLength: AppSpacing.small)

                    splitEvenlyButton
                }

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    sectionHeader
                    splitEvenlyButton
                }
            }

            ForEach(participantIds, id: \.self) { participantId in
                CreateExpenseCustomShareRow(
                    displayName: participantNamesById[participantId]
                        ?? String(format: "user_format".localized, "\(participantId)"),
                    amountText: Binding(
                        get: { customShareInputs[participantId] ?? "" },
                        set: { customShareInputs[participantId] = $0 }
                    ),
                    currencyCode: currencyCode,
                    maxShareMinor: totalMinor,
                    palette: palette
                )
            }

            if let allocationSummaryText {
                Text(allocationSummaryText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    // The allocated-of-total figure updates on every keystroke
                    // in a share field, so the running total rolls.
                    .numericMoney(allocationSummaryText)
            }

            if !totalsMatch && !amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("error_custom_shares_total".localized)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private var sectionHeader: some View {
        AppSectionHeader(title: "custom_shares".localized)
    }

    @ViewBuilder
    private var splitEvenlyButton: some View {
        if totalMinor != nil, !participantIds.isEmpty {
            Button(action: fillSharesEvenly) {
                Text("action_split_evenly".localized)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    // Two lines are only ever reachable in the stacked branch,
                    // which hands the label the whole card width: the side-by-side
                    // branch is chosen precisely when the label fits on one line.
                    .lineLimit(2)
                    .frame(minHeight: AppIconSize.medium)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

private struct CreateExpenseCustomShareRow: View {
    let displayName: String
    @Binding var amountText: String
    var currencyCode: String = "UZS"
    /// The expense's total in minor units. A single person's share can never
    /// exceed the whole bill, so the field caps at it — an overpayment simply
    /// can't be typed, rather than only being flagged red after the fact.
    var maxShareMinor: Int? = nil
    let palette: ChatPalette

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Money entry is a 44pt-minimum target, and a fixed-width field clips
        // long names and amounts at accessibility sizes — so the row falls back
        // to a stacked layout exactly like the pair flow's custom shares.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.medium) {
                nameLabel
                Spacer(minLength: AppSpacing.medium)
                amountField
                    .frame(minWidth: 112, idealWidth: 140, maxWidth: 160)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                nameLabel
                amountField
            }
        }
        .padding(.vertical, AppSpacing.xSmall)
    }

    private var nameLabel: some View {
        Text(displayName)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var amountField: some View {
        TextField("0", text: $amountText)
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: 48)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            .keyboardType(.decimalPad)
            // The person's name is the only thing naming this field on screen.
            .accessibilityLabel(displayName)
            // Shares are read against a grouped running total right below them
            // and are submitted as their own `amount` strings, so they take the
            // one shared pass: currency fraction rule (UZS is zero-decimal),
            // domain ceiling, then a cap at the whole bill. The money parser
            // strips the grouping spaces again on submit.
            .onChange(of: amountText) { newValue in
                let normalized = MoneyInput.normalizedForDisplay(
                    newValue,
                    currencyCode: currencyCode,
                    capMinor: maxShareMinor
                )
                if normalized != newValue {
                    amountText = normalized
                }
            }
            // A share typed under USD keeps its cents when the picker moves to
            // UZS unless the new code is fed back through the same pass.
            .onChange(of: currencyCode) { newCode in
                let normalized = MoneyInput.normalizedForDisplay(
                    amountText,
                    currencyCode: newCode,
                    capMinor: maxShareMinor
                )
                if normalized != amountText {
                    amountText = normalized
                }
            }
            .onAppear {
                amountText = MoneyInput.normalizedForDisplay(
                    amountText,
                    currencyCode: currencyCode,
                    capMinor: maxShareMinor
                )
            }
    }
}
