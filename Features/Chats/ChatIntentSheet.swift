import SwiftUI

private struct DebtParticipantOption: Identifiable {
    let id: Int
    let title: String
}

struct ChatIntentSheet: View {
    @Binding var intent: ChatIntent
    let members: [GroupMember]
    let currentUserId: Int?
    let isSubmitting: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("review".localized) {
                    TextField("label_title".localized, text: $intent.title)

                    TextField("label_amount".localized, text: amountBinding)
                        .keyboardType(.decimalPad)

                    Picker("label_type".localized, selection: $intent.type) {
                        Text("Expense").tag(ChatIntentType.expense)
                        Text("Debt").tag(ChatIntentType.debt)
                    }
                    .pickerStyle(.menu)

                    Picker("label_currency".localized, selection: $intent.currency) {
                        Text("UZS").tag("UZS")
                        Text("USD").tag("USD")
                    }
                    .pickerStyle(.menu)

                    if intent.type == .debt {
                        Picker("label_mode".localized, selection: $intent.isBorrowerCurrentUser) {
                            Text("I Borrow").tag(true)
                            Text("I Lend").tag(false)
                        }
                        .pickerStyle(.menu)

                        // This block was originally for Split type, but the instruction moves it to an else branch
                        // if !members.isEmpty {
                        //     Picker("Split", selection: $intent.debtSplitType) {
                        //         ForEach(SplitType.allCases, id: \.self) { split in
                        //             Text(split.title).tag(split)
                        //         }
                        //     }
                        //     .pickerStyle(.menu)
                        // }
                    } else { // This else branch is new for the Split picker
                        Picker("label_split".localized, selection: $intent.debtSplitType) {
                            ForEach(SplitType.allCases, id: \.self) { type in
                                Text(type.title).tag(type)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                Section("section_people".localized) {
                    if !nonCurrentMembers.isEmpty {
                        if intent.type == .expense {
                            ForEach(nonCurrentMembers) { member in
                                Toggle(isOn: participantBinding(for: member.userId)) {
                                    Text(member.fullName ?? "User \(member.userId)")
                                }
                            }
                        } else { // This is the debt path
                            // Group logic - assuming viewModel.group and viewModel are available in context
                            // The original code had a Picker for counterparty here.
                            // The instruction replaces it with a conditional block that checks for viewModel.group
                            // and then has a Picker, or falls into "Pair logic".
                            // Since viewModel is not defined in the original code, I'll adapt the instruction
                            // to fit the existing structure as much as possible, assuming the intent is to
                            // replace the existing Picker and infoRow calls.

                            // Original: Picker("Counterparty", selection: selectionBinding)
                            // Instruction implies a new structure for group/pair logic.
                            // I will use the existing `selectionBinding` for the counterparty picker
                            // and then apply the new infoRow logic.

                            Picker("label_counterparty".localized, selection: selectionBinding) {
                                Text("select_option".localized).tag(0)
                                ForEach(nonCurrentMembers) { member in // Using nonCurrentMembers as per original context
                                    Text(member.fullName ?? String(format: "user_id_format".localized, member.userId)).tag(member.userId)
                                }
                            }

                            // The instruction's "Pair logic" seems to replace the original infoRow and ForEach for debt participants.
                            // I will apply the new infoRow logic here.
                            infoRow(title: "label_borrower".localized, value: borrowerLabel)
                            if intent.isBorrowerCurrentUser {
                                infoRow(title: "label_lenders".localized, value: "none_available".localized)
                            } else {
                                infoRow(title: "label_lenders".localized, value: "you".localized)
                            }

                            // The original code had a ForEach for debtParticipantOptions here.
                            // The instruction removes it, so I will remove it.
                            // if !debtParticipantOptions.isEmpty {
                            //     ForEach(debtParticipantOptions) { option in
                            //         Toggle(isOn: participantBinding(for: option.id)) {
                            //             Text(option.title)
                            //         }
                            //     }
                            // } else {
                            //     infoRow(title: "Lenders", value: "None available")
                            // }
                        }
                    } else {
                        infoRow(title: "label_with".localized, value: counterpartyLabel)
                    }
                }

                // The condition for this section is changed and the title is localized.
                // The instruction simplifies the condition and localizes the title.
                if intent.debtSplitType == .custom {
                    Section("section_custom_amounts".localized) {
                        ForEach(selectedDebtParticipantOptions) { option in
                            HStack {
                                Text(option.title)
                                Spacer()
                                TextField("0", text: customAmountBinding(for: option.id))
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    }
                }

                Section("section_original_message".localized) {
                    Text(intent.rawText) // Changed from intent.rawText to originalText in instruction, but originalText is not defined. Keeping intent.rawText.
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChatBackground())
            .navigationTitle("review_draft_title".localized)
            .navigationBarTitleDisplayMode(.inline) // Added from instruction
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized, action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSubmitting ? "status_creating".localized : "button_create".localized, action: onConfirm)
                        .disabled(isSubmitting) // Condition changed from !canSubmit || isSubmitting
                }
            }
            .onAppear { ensureDefaultsForCurrentType() }
            .onChange(of: intent.type) { _ in ensureDefaultsForCurrentType() }
            .onChange(of: intent.isBorrowerCurrentUser) { _ in
                sanitizeDebtParticipantsForBorrower()
                ensureDefaultsForCurrentType()
            }
            .onChange(of: intent.counterpartyId) { _ in
                sanitizeDebtParticipantsForBorrower()
                ensureDefaultsForCurrentType()
            }
            .onChange(of: intent.debtSplitType) { _ in ensureCustomDebtAmounts() }
            .onChange(of: intent.participantIds) { _ in ensureCustomDebtAmounts() }
            .onChange(of: intent.amount) { _ in ensureCustomDebtAmounts() }
        }
    }

    private var nonCurrentMembers: [GroupMember] {
        if let currentUserId {
            return members.filter { $0.userId != currentUserId }
        }
        return members
    }

    private var selectionBinding: Binding<Int> {
        Binding(
            get: { intent.counterpartyId ?? 0 },
            set: { newValue in
                intent.counterpartyId = newValue == 0 ? nil : newValue
                if let match = members.first(where: { $0.userId == newValue }) {
                    intent.counterpartyName = match.fullName
                } else if newValue == 0 {
                    intent.counterpartyName = nil
                }
            }
        )
    }

    private var amountBinding: Binding<String> {
        Binding(
            get: {
                guard intent.amount > 0 else { return "" }
                let formatter = NumberFormatter()
                formatter.numberStyle = .decimal
                formatter.groupingSeparator = " "
                formatter.maximumFractionDigits = 0
                return formatter.string(from: NSNumber(value: intent.amount)) ?? String(intent.amount)
            },
            set: { newValue in
                let digits = newValue.filter { $0.isNumber }
                intent.amount = Int(digits) ?? 0
            }
        )
    }

    private var borrowerLabel: String {
        if intent.isBorrowerCurrentUser {
            return "you".localized
        } else {
            return intent.counterpartyName ?? "not_selected".localized
        }
    }

    private var counterpartyLabel: String {
        intent.counterpartyName ?? "not_selected".localized
    }

    private var resolvedBorrowerId: Int? {
        intent.isBorrowerCurrentUser ? currentUserId : intent.counterpartyId
    }

    private var debtParticipantCandidateIds: [Int] {
        var ids = Set(members.map(\.userId))
        if let currentUserId {
            ids.insert(currentUserId)
        }
        if let borrowerId = resolvedBorrowerId {
            ids.remove(borrowerId)
        }
        return ids.sorted()
    }

    private var debtParticipantOptions: [DebtParticipantOption] {
        debtParticipantCandidateIds.map {
            DebtParticipantOption(id: $0, title: displayName(for: $0))
        }
    }

    private var selectedExpenseParticipantIds: Set<Int> {
        let allowedIds = Set(nonCurrentMembers.map(\.userId))
        return intent.participantIds.intersection(allowedIds)
    }

    private var selectedDebtParticipantIds: Set<Int> {
        let allowedIds = Set(debtParticipantCandidateIds)
        return intent.participantIds.intersection(allowedIds)
    }

    private var selectedDebtParticipantOptions: [DebtParticipantOption] {
        debtParticipantOptions.filter { selectedDebtParticipantIds.contains($0.id) }
    }

    private var canSubmit: Bool {
        if members.isEmpty {
            return true
        }

        if intent.type == .expense {
            return nonCurrentMembers.isEmpty || !selectedExpenseParticipantIds.isEmpty
        }

        let borrowerResolved = intent.isBorrowerCurrentUser ? currentUserId != nil : intent.counterpartyId != nil
        guard borrowerResolved else { return false }
        guard !selectedDebtParticipantIds.isEmpty else { return false }

        if intent.debtSplitType == .custom {
            return selectedDebtParticipantIds.allSatisfy { (intent.debtCustomAmounts[$0] ?? 0) > 0 }
        }

        return true
    }

    @ViewBuilder
    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }

    private func participantBinding(for id: Int) -> Binding<Bool> {
        Binding(
            get: { intent.participantIds.contains(id) },
            set: { isOn in
                if isOn {
                    intent.participantIds.insert(id)
                } else {
                    intent.participantIds.remove(id)
                    intent.debtCustomAmounts.removeValue(forKey: id)
                }
            }
        )
    }

    private func customAmountBinding(for id: Int) -> Binding<String> {
        Binding(
            get: {
                guard let amount = intent.debtCustomAmounts[id], amount > 0 else { return "" }
                return String(format: "%.0f", Double(amount) / 100.0) // Changed from String(amount)
            },
            set: { newValue in
                if let val = Double(newValue) { // Changed logic for setting amount
                    intent.debtCustomAmounts[id] = Int(val * 100)
                } else {
                    intent.debtCustomAmounts[id] = 0
                }
            }
        )
    }

    private var payerLabel: String { // New property from instruction
        // Simplified
        if !intent.isBorrowerCurrentUser {
            return "you".localized
        }
        return String(format: "user_id_format".localized, intent.counterpartyId ?? 0)
    }

    private func displayName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "You"
        }
        if let name = members.first(where: { $0.userId == userId })?.fullName,
           !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        return "User \(userId)"
    }

    private func ensureDefaultsForCurrentType() {
        if intent.type == .expense {
            ensureDefaultExpenseParticipants()
        } else {
            ensureDefaultDebtParticipants()
        }
    }

    private func ensureDefaultExpenseParticipants() {
        guard !nonCurrentMembers.isEmpty else { return }
        if selectedExpenseParticipantIds.isEmpty {
            intent.participantIds = Set(nonCurrentMembers.map(\.userId))
        }
    }

    private func ensureDefaultDebtParticipants() {
        guard !members.isEmpty else { return }

        if intent.counterpartyId == nil, let first = nonCurrentMembers.first {
            intent.counterpartyId = first.userId
            intent.counterpartyName = first.fullName
        }

        sanitizeDebtParticipantsForBorrower()

        if selectedDebtParticipantIds.isEmpty {
            if intent.isBorrowerCurrentUser {
                if let counterpartyId = intent.counterpartyId,
                   debtParticipantCandidateIds.contains(counterpartyId) {
                    intent.participantIds = [counterpartyId]
                } else if let first = debtParticipantCandidateIds.first {
                    intent.participantIds = [first]
                }
            } else if let currentUserId,
                      debtParticipantCandidateIds.contains(currentUserId) {
                intent.participantIds = [currentUserId]
            } else if let first = debtParticipantCandidateIds.first {
                intent.participantIds = [first]
            }
        }

        ensureCustomDebtAmounts()
    }

    private func sanitizeDebtParticipantsForBorrower() {
        guard intent.type == .debt else { return }
        let allowed = Set(debtParticipantCandidateIds)
        intent.participantIds = intent.participantIds.intersection(allowed)
        intent.debtCustomAmounts = intent.debtCustomAmounts.filter { allowed.contains($0.key) }
    }

    private func ensureCustomDebtAmounts() {
        guard intent.type == .debt, intent.debtSplitType == .custom else {
            intent.debtCustomAmounts = intent.debtCustomAmounts.filter { intent.participantIds.contains($0.key) }
            return
        }

        let selectedIds = selectedDebtParticipantIds.sorted()
        guard !selectedIds.isEmpty else {
            intent.debtCustomAmounts = [:]
            return
        }

        let defaults = distributeAmount(max(intent.amount, selectedIds.count), across: selectedIds)
        var next = intent.debtCustomAmounts.filter { selectedDebtParticipantIds.contains($0.key) && $0.value > 0 }

        for id in selectedIds where (next[id] ?? 0) <= 0 {
            next[id] = defaults[id] ?? 1
        }

        intent.debtCustomAmounts = next
    }

    private func distributeAmount(_ amount: Int, across participantIds: [Int]) -> [Int: Int] {
        guard !participantIds.isEmpty else { return [:] }
        let base = amount / participantIds.count
        let remainder = amount % participantIds.count
        var result: [Int: Int] = [:]
        for (index, userId) in participantIds.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }
        return result
    }
}
