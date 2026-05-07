import SwiftUI

struct CreateExpenseHeroSection: View {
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
                Image(systemName: "cart.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Text("new_expense_draft".localized)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(.primary)

            Text("create_expense_subtitle".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .chatCardStyle(cornerRadius: 22)
    }
}

struct CreateExpenseFormSection: View {
    @Binding var draft: CreateGroupExpenseDraft
    let palette: ChatPalette
    let currencyOptions: [String]
    var focusedField: FocusState<CreateExpenseView.FocusField?>.Binding

    var body: some View {
        VStack(spacing: 14) {
            CreateExpenseDraftField(
                title: "title".localized,
                placeholder: "placeholder_dinner".localized,
                text: $draft.title,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField,
                isTitleField: true
            )

            CreateExpenseDraftField(
                title: "planned_amount".localized,
                placeholder: "0",
                text: $draft.amount,
                currencyCode: draft.currencyCode,
                palette: palette,
                keyboard: .decimalPad,
                showCurrency: true,
                focusedField: focusedField
            )

            CreateExpenseCurrencyPicker(
                selection: $draft.currencyCode,
                options: currencyOptions,
                palette: palette
            )

            CreateExpenseDraftField(
                title: "Period",
                placeholder: "April 2026",
                text: $draft.period,
                currencyCode: draft.currencyCode,
                palette: palette,
                focusedField: focusedField
            )

            CreateExpenseDraftField(
                title: "Due date",
                placeholder: "YYYY-MM-DD",
                text: $draft.dueDate,
                currencyCode: draft.currencyCode,
                palette: palette,
                keyboard: .numbersAndPunctuation,
                focusedField: focusedField
            )

            CreateExpenseSplitPicker(
                selection: $draft.splitType,
                palette: palette
            )
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 22)
    }
}

struct CreateExpenseParticipantsSection: View {
    let selectableMembers: [GroupMember]
    let selectedMemberIds: Set<Int>
    let isLoadingMembers: Bool
    let membersLoadError: String?
    let memberNamesById: [Int: String]
    let palette: ChatPalette
    let onToggle: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("participants".localized)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.primary)

            CreateExpenseMemberToggleRow(
                initials: "ME",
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
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 4)
            } else if selectableMembers.isEmpty {
                Text("no_members_available".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(selectableMembers) { member in
                    let presentation = CreateExpenseSectionSupport.memberPresentation(for: member)

                    CreateExpenseMemberToggleRow(
                        initials: presentation.initials,
                        name: memberNamesById[member.userId] ?? presentation.displayName,
                        subtitle: member.role.title,
                        isSelected: selectedMemberIds.contains(member.userId),
                        isLocked: false
                    )
                    .onTapGesture {
                        onToggle(member.userId)
                    }
                }
            }

            if let membersLoadError {
                Text(membersLoadError)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 20)
    }
}

struct CreateExpenseCustomSharesSection: View {
    let participantIds: [Int]
    let participantNamesById: [Int: String]
    @Binding var customShareInputs: [Int: String]
    let amountText: String
    let totalsMatch: Bool
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("custom_shares".localized)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.primary)

            ForEach(participantIds, id: \.self) { participantId in
                CreateExpenseCustomShareRow(
                    displayName: participantNamesById[participantId]
                        ?? String(format: "user_format".localized, "\(participantId)"),
                    amountText: Binding(
                        get: { customShareInputs[participantId] ?? "" },
                        set: { customShareInputs[participantId] = $0 }
                    ),
                    palette: palette
                )
            }

            if !totalsMatch && !amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("error_custom_shares_total".localized)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppColors.error)
            }
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 20)
    }
}

private struct CreateExpenseCustomShareRow: View {
    let displayName: String
    @Binding var amountText: String
    let palette: ChatPalette

    var body: some View {
        HStack(spacing: 8) {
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
