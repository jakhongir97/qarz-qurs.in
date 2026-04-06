import SwiftUI

struct ChatIntentReviewSection: View {
    @Binding var intent: ChatIntent
    let members: [GroupMember]
    let currencyOptions: [String]
    let amountBinding: Binding<String>

    var body: some View {
        Section("review".localized) {
            TextField("label_title".localized, text: $intent.title)

            TextField("label_amount".localized, text: amountBinding)
                .keyboardType(.numberPad)

            Picker("label_type".localized, selection: $intent.type) {
                Text("type_expense".localized).tag(ChatIntentType.expense)
                Text("type_debt".localized).tag(ChatIntentType.debt)
            }
            .pickerStyle(.menu)

            Picker("label_currency".localized, selection: $intent.currency) {
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.menu)

            if intent.type == .debt {
                Picker("label_borrower".localized, selection: $intent.isBorrowerCurrentUser) {
                    Text("mode_i_borrow".localized).tag(true)
                    Text("mode_i_lend".localized).tag(false)
                }
                .pickerStyle(.menu)

                Picker("label_mode".localized, selection: $intent.debtMode) {
                    ForEach(DebtMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.menu)

                if !members.isEmpty {
                    Picker("label_split".localized, selection: $intent.debtSplitType) {
                        ForEach(SplitType.allCases, id: \.self) { split in
                            Text(split.title).tag(split)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }

            if intent.type == .expense && !members.isEmpty {
                Picker("label_split".localized, selection: $intent.debtSplitType) {
                    ForEach(SplitType.allCases, id: \.self) { split in
                        Text(split.title).tag(split)
                    }
                }
                .pickerStyle(.menu)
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
        Section("section_people".localized) {
            if !nonCurrentMembers.isEmpty {
                if intentType == .expense {
                    ForEach(memberOptions) { option in
                        Toggle(isOn: participantBinding(option.id)) {
                            Text(option.title)
                        }
                    }
                } else {
                    Picker("label_counterparty".localized, selection: selectionBinding) {
                        Text("select_option".localized).tag(0)
                        ForEach(memberOptions) { option in
                            Text(option.title).tag(option.id)
                        }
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
        Section("section_custom_amounts".localized) {
            ForEach(options) { option in
                HStack {
                    Text(option.title)
                    Spacer()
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
        Section("section_original_message".localized) {
            Text(rawText)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ChatIntentInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
