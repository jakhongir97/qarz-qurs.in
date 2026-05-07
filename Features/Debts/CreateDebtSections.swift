import SwiftUI

struct CreateDebtHeroSection: View {
    let palette: ChatPalette

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 64, height: 64)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
                    )
                Image(systemName: "banknote.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Text("new_debt_draft".localized)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(.primary)

            Text("create_debt_subtitle".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .chatCardStyle(cornerRadius: 22)
    }
}

struct CreateDebtFormSection: View {
    @Binding var draft: CreateGroupDebtDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    var focusedField: FocusState<CreateDebtView.FocusField?>.Binding
    let onSelectLenders: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            CreateDebtDraftField(
                title: "title".localized,
                placeholder: "placeholder_loan".localized,
                text: $draft.title,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField,
                isTitleField: true
            )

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
                title: "Period",
                placeholder: "April 2026",
                text: $draft.period,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField
            )

            CreateDebtDraftField(
                title: "Due date",
                placeholder: "YYYY-MM-DD",
                text: $draft.dueDate,
                currencyCode: draft.currencyCode,
                palette: palette,
                keyboard: .numbersAndPunctuation,
                focusedField: focusedField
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
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 22)
    }
}

struct CreateDebtCustomAmountsSection: View {
    let selectedMemberIds: [Int]
    @Binding var customAmountInputs: [Int: String]
    let lenderNamesById: [Int: String]
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("custom_amounts".localized)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.primary)

            ForEach(selectedMemberIds, id: \.self) { userId in
                CreateDebtCustomAmountRow(
                    userId: userId,
                    displayName: lenderNamesById[userId] ?? "User #\(userId)",
                    amountText: Binding(
                        get: { customAmountInputs[userId] ?? "" },
                        set: { customAmountInputs[userId] = $0 }
                    ),
                    palette: palette
                )
            }
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 20)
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
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text(
                        selectedCount == 0
                            ? "select_lenders".localized
                            : String(format: "lenders_selected_count".localized, selectedCount)
                    )
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(12)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CreateDebtCustomAmountRow: View {
    let userId: Int
    let displayName: String
    @Binding var amountText: String
    let palette: ChatPalette

    var body: some View {
        HStack {
            Text(displayName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            TextField("0", text: $amountText)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
                .keyboardType(.decimalPad)
                .frame(width: 124)
        }
    }
}
