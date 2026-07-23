import SwiftUI

struct CreateDebtFormSection: View {
    @Binding var draft: CreateGroupDebtDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    let totalAmountPreviewText: String?
    var lenderNamesById: [Int: String] = [:]
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    let onSelectLenders: () -> Void
    @State private var showsOptions = false

    // The single most important fact of a debt — who will owe whom — must be
    // stated in words before submit, not implied by a picker count.
    private var directionText: String? {
        let names = draft.selectedMemberIds.compactMap { lenderNamesById[$0] }
        guard !names.isEmpty else { return nil }
        let joined = names.count <= 2
            ? names.joined(separator: ", ")
            : String(format: "lenders_selected_count".localized, names.count)
        return String(format: "debt_direction_borrow".localized, joined)
    }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            CreateDebtDraftField(
                title: "title".localized,
                placeholder: "placeholder_loan".localized,
                text: $draft.title,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField,
                isTitleField: true
            )

            if draft.splitType == .equal {
                CreateDebtDraftField(
                    title: "per_member_amount".localized,
                    placeholder: "0",
                    text: $draft.perMemberAmount,
                    currencyCode: draft.currencyCode,
                    palette: palette,
                    keyboard: .decimalPad,
                    showCurrency: true,
                    focusedField: focusedField
                )
            }

            CreateDebtLenderPickerButton(
                selectedCount: draft.selectedMemberIds.count,
                palette: palette,
                onSelectLenders: onSelectLenders
            )

            if let directionText {
                Label(directionText, systemImage: "arrow.uturn.left")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let totalAmountPreviewText {
                Divider()

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                        totalAmountLabel
                        Spacer(minLength: AppSpacing.medium)
                        totalAmount(totalAmountPreviewText, alignment: .trailing)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        totalAmountLabel
                        totalAmount(totalAmountPreviewText, alignment: .leading)
                    }
                }
            }

            DisclosureGroup(isExpanded: $showsOptions) {
                VStack(spacing: AppSpacing.large) {
                    CreateDebtModePicker(
                        title: "mode".localized,
                        selection: $draft.mode,
                        palette: palette
                    )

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
                        currencyCode: draft.currencyCode,
                        palette: palette,
                        focusedField: focusedField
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
    }

    private var totalAmountLabel: some View {
        Text("total_amount".localized)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.textSecondary)
    }

    private func totalAmount(_ value: String, alignment: TextAlignment) -> some View {
        Text(value)
            .font(.title3.weight(.bold))
            .monospacedDigit()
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
            Text("custom_amounts".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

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
    let selectedCount: Int
    let palette: ChatPalette
    let onSelectLenders: () -> Void

    var body: some View {
        Button(action: onSelectLenders) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("lenders".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text(
                        selectedCount == 0
                            ? "select_lenders".localized
                            : String(format: "lenders_selected_count".localized, selectedCount)
                    )
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: 64)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CreateDebtCustomAmountRow: View {
    let displayName: String
    @Binding var amountText: String
    let palette: ChatPalette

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
            .frame(minHeight: 48)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )
            .keyboardType(.decimalPad)
    }
}
