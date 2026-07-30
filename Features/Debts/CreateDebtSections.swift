import SwiftUI

struct CreateDebtFormSection: View {
    @Binding var draft: CreateGroupDebtDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    var lenderNamesById: [Int: String] = [:]
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    let onSelectLenders: () -> Void
    @State private var showsOptions = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedLenderNames: [String] {
        draft.selectedMemberIds.sorted().compactMap { lenderNamesById[$0] }
    }

    /// Creating a debt against the wrong person is the worst error this screen
    /// can produce, so the names stay visible instead of collapsing to a count.
    private var lendersSummaryText: String {
        let names = selectedLenderNames
        guard !names.isEmpty else { return "select_lenders".localized }
        guard names.count > 2 else { return names.joined(separator: ", ") }
        return String(
            format: "names_plus_more".localized,
            names.prefix(2).joined(separator: ", "),
            names.count - 2
        )
    }

    // The single most important fact of a debt — who will owe whom — must be
    // stated in words before submit, not implied by a picker count. A group debt
    // takes `creditor_id` and no direction, and this form always sends the
    // creator, so the statement is fixed: the selected people owe the creator.
    // It used to follow `mode`, which promised the opposite half the time.
    private var directionText: String? {
        guard !selectedLenderNames.isEmpty else { return nil }
        // `debt_direction_lend` was authored for the pair form, where the
        // substitution is exactly one person, and Russian agrees the verb with
        // its subject: "Aziza будет вам должен(-на)" is right for one name and
        // wrong for a list. The app ships no .stringsdict, so one string cannot
        // serve both arities and the plural gets its own key.
        let key = selectedLenderNames.count > 1 ? "debt_direction_lend_many" : "debt_direction_lend"
        let base = String(format: key.localized, lendersSummaryText)
        // REPAY_EXACT makes the net contract zero: the selected people pay the
        // creator, and then the creator returns the same amount. Stating only
        // the first leg described the opposite of what the debt does. Composed
        // exactly as DebtDetailSupport.swift:650 does on the detail screen.
        guard draft.mode == .repayExact else { return base }
        return base + " " + "debt_dir_repay_exact_stage_note".localized
    }

    private var directionSymbol: String {
        CreateDebtDirectionCopy.symbol(for: .theyOweMe)
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            CreateDebtDraftField(
                title: "title".localized,
                placeholder: "placeholder_loan".localized,
                text: $draft.title,
                palette: palette,
                focusedField: focusedField,
                focusValue: .title,
                submitLabel: .next,
                onSubmit: { focusedField.wrappedValue = .amount }
            )

            // A borrower knows the total they took, not the per-head share, so
            // the hero asks for the total and derives the rest.
            CreateDebtAmountHero(
                title: "total_amount".localized,
                text: $draft.totalAmount,
                currencyCode: draft.currencyCode,
                palette: palette,
                isEditable: draft.splitType == .equal,
                readOnlyValue: draft.totalAmountDigitsText,
                focusedField: focusedField
            )

            if draft.splitType == .equal, let perMemberText = draft.perMemberAmountPreviewText {
                Divider()

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                        perMemberLabel
                        Spacer(minLength: AppSpacing.medium)
                        derivedAmount(perMemberText, alignment: .trailing)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        perMemberLabel
                        derivedAmount(perMemberText, alignment: .leading)
                    }
                }

                // The total does not divide into identical legal shares, so the
                // debt has to be recorded as a custom split — the EQUAL wire
                // shape carries one `per_member_amount` for everybody
                // (`CreateDebtRequest.php:60-74`). Saying it here is the whole
                // point: the form used to reshape the request silently and the
                // finished debt then reported a split type nobody picked.
                if let remainderNotice = draft.equalSplitRemainderNotice {
                    Text(remainderNotice)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            CreateDebtLenderPickerButton(
                lenderNames: selectedLenderNames,
                summary: lendersSummaryText,
                palette: palette,
                onSelectLenders: onSelectLenders
            )

            // No direction picker here: this form always sends the author as
            // `creditor_id`, so everything it creates runs towards the author. The
            // limit is the form's, not the wire shape's — the server takes any
            // group member as the creditor — and the picker that used to sit here
            // never changed the direction, it only rewrote the settlement mode.
            if let directionText {
                Label(directionText, systemImage: directionSymbol)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text("debt_group_direction_note".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            // The settlement rule is not a secondary choice: it decides whether
            // the money ever has to come back. COLLECT_ONLY closes when the
            // amount is handed over, while REPAY_EXACT opens a reverse
            // obligation and holds the debtor to returning the exact sum. A
            // to'yona contribution recorded on the default therefore became a
            // binding return obligation that nobody was ever shown, because the
            // picker sat inside a collapsed More Options. It now reads directly
            // after the direction note, in order of consequence, and it carries
            // its own plain-language caption.
            CreateDebtModePicker(
                title: "label_mode".localized,
                selection: $draft.mode,
                palette: palette
            )

            DisclosureGroup(isExpanded: $showsOptions) {
                VStack(spacing: AppSpacing.large) {
                    CreateDebtSplitPicker(
                        title: "split_type".localized,
                        selection: $draft.splitType,
                        palette: palette
                    )

                    CreateDebtCurrencyPicker(
                        selection: $draft.currencyCode,
                        options: currencyOptions,
                        palette: palette
                    )

                    CreateDebtDraftField(
                        title: "label_period".localized,
                        placeholder: "placeholder_period".localized,
                        text: $draft.period,
                        palette: palette,
                        focusedField: focusedField,
                        focusValue: .period,
                        submitLabel: .done
                    )

                    AppDueDateField(
                        title: "label_due_date".localized,
                        isoDate: $draft.dueDate,
                        titleColor: palette.textSecondary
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
        // The card grows and shrinks as rows resolve; it should not jump.
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.splitType)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.perMemberAmountPreviewText)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.equalSplitRemainderNotice)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.selectedMemberIds)
        .animation(reduceMotion ? nil : AppMotion.standard, value: draft.mode)
    }

    private var perMemberLabel: some View {
        Text("per_member_amount".localized)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.textSecondary)
    }

    private func derivedAmount(_ value: String, alignment: TextAlignment) -> some View {
        Text(value)
            .font(.title3.weight(.bold))
            .numericMoney(value)
            .foregroundStyle(.primary)
            .multilineTextAlignment(alignment)
            .frame(maxWidth: .infinity, alignment: alignment == .trailing ? .trailing : .leading)
    }
}

struct CreateDebtCustomAmountsSection: View {
    let selectedMemberIds: [Int]
    @Binding var customAmountInputs: [Int: String]
    let lenderNamesById: [Int: String]
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "custom_amounts".localized)

            ForEach(Array(selectedMemberIds.enumerated()), id: \.element) { index, userId in
                if index > 0 {
                    Divider()
                }

                CreateDebtCustomAmountRow(
                    displayName: lenderNamesById[userId] ?? "member".localized,
                    amountText: Binding(
                        get: { customAmountInputs[userId] ?? "" },
                        set: { customAmountInputs[userId] = $0 }
                    ),
                    palette: palette
                )
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct CreateDebtLenderPickerButton: View {
    let lenderNames: [String]
    let summary: String
    let palette: ChatPalette
    let onSelectLenders: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var visibleAvatarNames: [String] {
        Array(lenderNames.prefix(4))
    }

    var body: some View {
        Button(action: onSelectLenders) {
            HStack(spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("lenders".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)

                    Text(summary)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if !lenderNames.isEmpty {
                        HStack(spacing: -AppSpacing.xSmall) {
                            ForEach(Array(visibleAvatarNames.enumerated()), id: \.offset) { _, name in
                                AppAvatar(name: name, size: AppIconSize.small)
                                    .overlay(
                                        Circle().stroke(palette.surfaceAlt, lineWidth: 2)
                                    )
                            }

                            if lenderNames.count > visibleAvatarNames.count {
                                Text("+\(lenderNames.count - visibleAvatarNames.count)")
                                    .font(.footnote.weight(.bold))
                                    .numericMoney(lenderNames.count)
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.leading, AppSpacing.small)
                            }
                        }
                        .padding(.top, 2)
                    }
                }

                Spacer(minLength: AppSpacing.small)

                // A modal picker is not a navigation push, so the affordance
                // says "edit" rather than pointing forward.
                if lenderNames.isEmpty {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.title3.weight(.semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppColors.primary)
                } else {
                    Text("edit".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .frame(minHeight: 64)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("lenders".localized)
        .accessibilityValue(summary)
    }
}

private struct CreateDebtCustomAmountRow: View {
    let displayName: String
    @Binding var amountText: String
    let palette: ChatPalette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.medium) {
                name
                Spacer(minLength: AppSpacing.medium)
                amountField
                    .frame(minWidth: 112, idealWidth: 140, maxWidth: 160)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                name
                amountField
            }
        }
        .padding(.vertical, AppSpacing.xSmall)
    }

    private var name: some View {
        Text(displayName)
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
    }

    private var amountField: some View {
        TextField("0", text: $amountText)
            .font(.body.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: AppIconSize.control)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
            )
            .keyboardType(.decimalPad)
            // The person's name is the only thing naming this field on screen.
            .accessibilityLabel(displayName)
            .onChange(of: amountText) { newValue in
                let grouped = PayFlowAmountFormatting.grouped(newValue)
                if grouped != newValue {
                    amountText = grouped
                }
            }
            .onAppear {
                amountText = PayFlowAmountFormatting.grouped(amountText)
            }
    }
}
