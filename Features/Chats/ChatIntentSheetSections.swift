import SwiftUI

struct ChatIntentReviewSection: View {
    @Binding var intent: ChatIntent
    let members: [GroupMember]
    let currencyOptions: [String]
    let amountBinding: Binding<String>

    var body: some View {
        ChatIntentSectionCard(title: "review".localized) {
            ChatIntentFieldRow(title: "label_title".localized) {
                TextField("label_title".localized, text: $intent.title)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.trailing)
            }

            ChatIntentFieldRow(title: "label_amount".localized) {
                TextField("0", text: amountBinding)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
            }

            ChatIntentFieldRow(title: "label_type".localized) {
                Picker("label_type".localized, selection: $intent.type) {
                    Text("type_expense".localized).tag(ChatIntentType.expense)
                    Text("type_debt".localized).tag(ChatIntentType.debt)
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            ChatIntentFieldRow(title: "label_currency".localized) {
                Picker("label_currency".localized, selection: $intent.currency) {
                    ForEach(currencyOptions, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            if intent.type == .debt {
                ChatIntentFieldRow(title: "label_borrower".localized) {
                    Picker("label_borrower".localized, selection: $intent.isBorrowerCurrentUser) {
                        Text("mode_i_borrow".localized).tag(true)
                        Text("mode_i_lend".localized).tag(false)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                ChatIntentFieldRow(title: "label_mode".localized) {
                    Picker("label_mode".localized, selection: $intent.debtMode) {
                        ForEach(DebtMode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                if !members.isEmpty {
                    ChatIntentFieldRow(title: "label_split".localized) {
                        Picker("label_split".localized, selection: $intent.debtSplitType) {
                            ForEach(SplitType.allCases, id: \.self) { split in
                                Text(split.title).tag(split)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                }
            }

            if intent.type == .expense && !members.isEmpty {
                ChatIntentFieldRow(title: "label_split".localized) {
                    Picker("label_split".localized, selection: $intent.debtSplitType) {
                        ForEach(SplitType.allCases, id: \.self) { split in
                            Text(split.title).tag(split)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
            }
        }
    }
}

struct ChatIntentPeopleSection: View {
    let intentType: ChatIntentType
    let nonCurrentMembers: [GroupMember]
    let memberOptions: [DebtParticipantOption]
    let debtParticipantOptions: [DebtParticipantOption]
    let selectionBinding: Binding<Int>
    let borrowerLabel: String
    let counterpartyLabel: String
    let participantBinding: (Int) -> Binding<Bool>

    var body: some View {
        ChatIntentSectionCard(title: "section_people".localized) {
            if !nonCurrentMembers.isEmpty {
                if intentType == .expense {
                    ForEach(memberOptions) { option in
                        Toggle(isOn: participantBinding(option.id)) {
                            Text(option.title)
                        }
                    }
                } else {
                    ChatIntentFieldRow(title: "label_counterparty".localized) {
                        Picker("label_counterparty".localized, selection: selectionBinding) {
                            Text("select_option".localized).tag(0)
                            ForEach(memberOptions) { option in
                                Text(option.title).tag(option.id)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }

                    ChatIntentInfoRow(title: "label_borrower".localized, value: borrowerLabel)

                    if !debtParticipantOptions.isEmpty {
                        ForEach(debtParticipantOptions) { option in
                            Toggle(isOn: participantBinding(option.id)) {
                                Text(option.title)
                            }
                        }
                    } else {
                        ChatIntentInfoRow(title: "label_lenders".localized, value: "none_available".localized)
                    }
                }
            } else {
                ChatIntentInfoRow(title: "label_with".localized, value: counterpartyLabel)
            }
        }
    }
}

struct ChatIntentCustomAmountsSection: View {
    let options: [DebtParticipantOption]
    let showsExpenseTotalError: Bool
    let customAmountBinding: (Int) -> Binding<String>

    var body: some View {
        ChatIntentSectionCard(title: "section_custom_amounts".localized) {
            ForEach(options) { option in
                ChatIntentFieldRow(title: option.title) {
                    TextField("0", text: customAmountBinding(option.id))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            }

            if showsExpenseTotalError {
                Text("error_custom_shares_total".localized)
                    .foregroundStyle(AppColors.error)
            }
        }
    }
}

struct ChatIntentOriginalMessageSection: View {
    let rawText: String

    var body: some View {
        ChatIntentSectionCard(title: "section_original_message".localized) {
            Text(rawText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct ChatIntentSectionCard<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            VStack(spacing: 0) {
                content
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct ChatIntentFieldRow<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.medium) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer(minLength: AppSpacing.small)
            content
                .font(.system(size: 13, weight: .semibold))
        }
        .padding(.vertical, AppSpacing.small)
    }
}

private struct ChatIntentInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.medium) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, AppSpacing.small)
    }
}
