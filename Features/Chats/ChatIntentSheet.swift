import SwiftUI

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
        ChatIntentSheetSupport.currencyOptions(from: supportedCurrencyCodesStorage)
    }

    private var nonCurrentMembers: [GroupMember] {
        ChatIntentSheetSupport.nonCurrentMembers(from: members, currentUserId: currentUserId)
    }

    private var memberOptions: [DebtParticipantOption] {
        ChatIntentSheetSupport.participantOptions(
            from: members,
            currentUserId: currentUserId,
            displayName: displayName(for:)
        )
    }

    private var debtParticipantOptions: [DebtParticipantOption] {
        ChatIntentSheetSupport.debtParticipantOptions(
            intent: intent,
            members: members,
            currentUserId: currentUserId,
            displayName: displayName(for:)
        )
    }

    private var customAmountParticipantOptions: [DebtParticipantOption] {
        ChatIntentSheetSupport.customAmountParticipantOptions(
            intent: intent,
            members: members,
            currentUserId: currentUserId,
            displayName: displayName(for:)
        )
    }

    private var expenseCustomShareTotalMatches: Bool {
        ChatIntentSheetSupport.expenseCustomShareTotalMatches(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
    }

    private var canSubmit: Bool {
        ChatIntentSheetSupport.canSubmit(
            intent: intent,
            members: members,
            currentUserId: currentUserId
        )
    }

    private var borrowerLabel: String {
        ChatIntentSheetSupport.borrowerLabel(for: intent)
    }

    private var counterpartyLabel: String {
        ChatIntentSheetSupport.counterpartyLabel(for: intent)
    }

    var body: some View {
        NavigationStack {
            Form {
                ChatIntentReviewSection(
                    intent: $intent,
                    members: members,
                    currencyOptions: currencyOptions,
                    amountBinding: amountBinding
                )

                ChatIntentPeopleSection(
                    intentType: intent.type,
                    nonCurrentMembers: nonCurrentMembers,
                    memberOptions: memberOptions,
                    debtParticipantOptions: debtParticipantOptions,
                    selectionBinding: selectionBinding,
                    borrowerLabel: borrowerLabel,
                    counterpartyLabel: counterpartyLabel,
                    participantBinding: participantBinding(for:)
                )

                if intent.debtSplitType == .custom && !customAmountParticipantOptions.isEmpty {
                    ChatIntentCustomAmountsSection(
                        options: customAmountParticipantOptions,
                        showsExpenseTotalError: intent.type == .expense && !expenseCustomShareTotalMatches,
                        customAmountBinding: customAmountBinding(for:)
                    )
                }

                ChatIntentOriginalMessageSection(rawText: intent.rawText)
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
            .onAppear(perform: handleAppear)
            .onChange(of: intent.type) { _ in handleIntentTypeChange() }
            .onChange(of: intent.isBorrowerCurrentUser) { _ in handleDebtIdentityChange() }
            .onChange(of: intent.counterpartyId) { _ in handleDebtIdentityChange() }
            .onChange(of: intent.debtSplitType) { _ in handleCustomAmountsChange() }
            .onChange(of: intent.participantIds) { _ in handleCustomAmountsChange() }
            .onChange(of: intent.amount) { _ in handleCustomAmountsChange() }
            .onChange(of: supportedCurrencyCodesStorage) { _ in handleSupportedCurrenciesChange() }
            .onChange(of: intent.currency) { newValue in handleCurrencyChange(newValue) }
        }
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
            get: { ChatIntentSheetSupport.amountText(from: intent.amount) },
            set: { newValue in intent.amount = ChatIntentSheetSupport.parsedAmount(from: newValue) }
        )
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
        MoneyChatParticipantSupport.memberDisplayName(
            for: userId,
            currentUserId: currentUserId,
            members: members,
            currentUserLabel: "you".localized,
            fallbackFormat: "user_id_format".localized
        )
    }

    private func handleAppear() {
        ensureDefaultsForCurrentType()
        ensureCurrencySelection()
    }

    private func handleIntentTypeChange() {
        ensureDefaultsForCurrentType()
    }

    private func handleDebtIdentityChange() {
        ensureDefaultsForCurrentType()
    }

    private func handleCustomAmountsChange() {
        ensureCustomAmounts()
    }

    private func handleSupportedCurrenciesChange() {
        ensureCurrencySelection()
    }

    private func handleCurrencyChange(_ newValue: String) {
        preferredPayCurrencyCode = MoneyCodec.normalizedCurrencyCode(newValue) ?? "DEFAULT"
    }

    private func ensureCurrencySelection() {
        ChatIntentSheetSupport.ensureCurrencySelection(
            intent: &intent,
            preferredPayCurrencyCode: preferredPayCurrencyCode,
            supportedCurrencyCodesStorage: supportedCurrencyCodesStorage
        )
    }

    private func ensureDefaultsForCurrentType() {
        ChatIntentSheetSupport.ensureDefaultsForCurrentType(
            intent: &intent,
            members: members,
            currentUserId: currentUserId
        )
    }

    private func ensureCustomAmounts() {
        ChatIntentSheetSupport.ensureCustomAmounts(
            intent: &intent,
            members: members,
            currentUserId: currentUserId
        )
    }
}
