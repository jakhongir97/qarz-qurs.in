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
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    private var currencyOptions: [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
    }

    var body: some View {
        NavigationStack {
            Form {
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

                Section("section_people".localized) {
                    if !nonCurrentMembers.isEmpty {
                        if intent.type == .expense {
                            ForEach(nonCurrentMembers) { member in
                                Toggle(isOn: participantBinding(for: member.userId)) {
                                    Text(member.resolvedFullName ?? String(format: "user_id_format".localized, member.userId))
                                }
                            }
                        } else {
                            Picker("label_counterparty".localized, selection: selectionBinding) {
                                Text("select_option".localized).tag(0)
                                ForEach(nonCurrentMembers) { member in
                                    Text(member.resolvedFullName ?? String(format: "user_id_format".localized, member.userId)).tag(member.userId)
                                }
                            }

                            infoRow(title: "label_borrower".localized, value: borrowerLabel)

                            if !debtParticipantOptions.isEmpty {
                                ForEach(debtParticipantOptions) { option in
                                    Toggle(isOn: participantBinding(for: option.id)) {
                                        Text(option.title)
                                    }
                                }
                            } else {
                                infoRow(title: "label_lenders".localized, value: "none_available".localized)
                            }
                        }
                    } else {
                        infoRow(title: "label_with".localized, value: counterpartyLabel)
                    }
                }

                if intent.debtSplitType == .custom && !customAmountParticipantOptions.isEmpty {
                    Section("section_custom_amounts".localized) {
                        ForEach(customAmountParticipantOptions) { option in
                            HStack {
                                Text(option.title)
                                Spacer()
                                TextField("0", text: customAmountBinding(for: option.id))
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                            }
                        }

                        if intent.type == .expense && !expenseCustomShareTotalMatches {
                            Text("error_custom_shares_total".localized)
                                .foregroundStyle(AppColors.error)
                        }
                    }
                }

                Section("section_original_message".localized) {
                    Text(intent.rawText)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChatBackground())
            .navigationTitle("review_draft_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized, action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSubmitting ? "status_creating".localized : "button_create".localized, action: onConfirm)
                        .disabled(!canSubmit || isSubmitting)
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
            .onChange(of: intent.debtSplitType) { _ in ensureCustomAmounts() }
            .onChange(of: intent.participantIds) { _ in ensureCustomAmounts() }
            .onChange(of: intent.amount) { _ in ensureCustomAmounts() }
            .onChange(of: supportedCurrencyCodesStorage) { _ in
                ensureCurrencySelection()
            }
            .onChange(of: intent.currency) { newValue in
                preferredPayCurrencyCode = MoneyCodec.normalizedCurrencyCode(newValue) ?? "DEFAULT"
            }
            .onAppear {
                ensureCurrencySelection()
            }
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
                    intent.counterpartyName = match.resolvedFullName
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

    private func ensureCurrencySelection() {
        let options = currencyOptions
        if !options.contains(intent.currency) {
            intent.currency = CurrencyPreferences.defaultSelection(
                preferredRaw: preferredPayCurrencyCode,
                supportedRaw: supportedCurrencyCodesStorage
            )
        }
    }

    private var borrowerLabel: String {
        if intent.isBorrowerCurrentUser {
            return "you".localized
        }
        return counterpartyLabel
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

    private var expenseCustomParticipantIds: [Int] {
        var ids = selectedExpenseParticipantIds
        if let currentUserId {
            ids.insert(currentUserId)
        }
        return Array(ids).sorted()
    }

    private var expenseCustomParticipantOptions: [DebtParticipantOption] {
        expenseCustomParticipantIds.map { participantId in
            DebtParticipantOption(id: participantId, title: displayName(for: participantId))
        }
    }

    private var selectedDebtParticipantIds: Set<Int> {
        let allowedIds = Set(debtParticipantCandidateIds)
        return intent.participantIds.intersection(allowedIds)
    }

    private var selectedDebtParticipantOptions: [DebtParticipantOption] {
        debtParticipantOptions.filter { selectedDebtParticipantIds.contains($0.id) }
    }

    private var customAmountParticipantOptions: [DebtParticipantOption] {
        if intent.type == .expense {
            return expenseCustomParticipantOptions
        }
        return selectedDebtParticipantOptions
    }

    private var expenseCustomShareTotalMatches: Bool {
        guard intent.type == .expense, intent.debtSplitType == .custom else { return true }
        guard intent.amount > 0 else { return false }
        guard !expenseCustomParticipantIds.isEmpty else { return false }

        let customAmounts = expenseCustomParticipantIds.compactMap { intent.debtCustomAmounts[$0] }
        guard customAmounts.count == expenseCustomParticipantIds.count else { return false }
        return customAmounts.reduce(0, +) == intent.amount
    }

    private var canSubmit: Bool {
        if members.isEmpty {
            return true
        }

        if intent.type == .expense {
            guard nonCurrentMembers.isEmpty || !selectedExpenseParticipantIds.isEmpty else { return false }
            if intent.debtSplitType == .custom {
                let allPositive = expenseCustomParticipantIds.allSatisfy { (intent.debtCustomAmounts[$0] ?? 0) > 0 }
                return allPositive && expenseCustomShareTotalMatches
            }
            return true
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
                return String(amount)
            },
            set: { newValue in
                let digits = newValue.filter { $0.isNumber }
                if let amount = Int(digits), amount > 0 {
                    intent.debtCustomAmounts[id] = amount
                } else {
                    intent.debtCustomAmounts.removeValue(forKey: id)
                }
            }
        )
    }

    private func displayName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "you".localized
        }
        if let name = members.first(where: { $0.userId == userId })?.resolvedFullName,
           !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        return String(format: "user_id_format".localized, userId)
    }

    private func ensureDefaultsForCurrentType() {
        if intent.type == .expense {
            ensureDefaultExpenseParticipants()
        } else {
            ensureDefaultDebtParticipants()
        }
    }

    private func ensureDefaultExpenseParticipants() {
        let allowed = Set(nonCurrentMembers.map(\.userId))
        intent.participantIds = intent.participantIds.intersection(allowed)

        guard !nonCurrentMembers.isEmpty else {
            ensureCustomAmounts()
            return
        }

        if selectedExpenseParticipantIds.isEmpty {
            intent.participantIds = Set(nonCurrentMembers.map(\.userId))
        }

        ensureCustomAmounts()
    }

    private func ensureDefaultDebtParticipants() {
        guard !members.isEmpty else { return }

        if intent.counterpartyId == nil, let first = nonCurrentMembers.first {
            intent.counterpartyId = first.userId
            intent.counterpartyName = first.resolvedFullName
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

        ensureCustomAmounts()
    }

    private func sanitizeDebtParticipantsForBorrower() {
        guard intent.type == .debt else { return }
        let allowed = Set(debtParticipantCandidateIds)
        intent.participantIds = intent.participantIds.intersection(allowed)
        intent.debtCustomAmounts = intent.debtCustomAmounts.filter { allowed.contains($0.key) }
    }

    private func ensureCustomAmounts() {
        if intent.type == .expense {
            ensureCustomExpenseAmounts()
        } else {
            ensureCustomDebtAmounts()
        }
    }

    private func ensureCustomExpenseAmounts() {
        let selectedIds = expenseCustomParticipantIds

        guard intent.debtSplitType == .custom else {
            intent.debtCustomAmounts = intent.debtCustomAmounts.filter { selectedIds.contains($0.key) }
            return
        }

        guard !selectedIds.isEmpty else {
            intent.debtCustomAmounts = [:]
            return
        }

        let defaults = distributeAmount(max(intent.amount, selectedIds.count), across: selectedIds)
        var next = intent.debtCustomAmounts.filter { selectedIds.contains($0.key) && $0.value > 0 }

        for id in selectedIds where (next[id] ?? 0) <= 0 {
            next[id] = defaults[id] ?? 1
        }

        intent.debtCustomAmounts = next
    }

    private func ensureCustomDebtAmounts() {
        guard intent.debtSplitType == .custom else {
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
