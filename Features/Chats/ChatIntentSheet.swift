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
                Section("Review") {
                    Picker("Type", selection: $intent.type) {
                        ForEach(ChatIntentType.allCases, id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }

                    TextField("Amount", text: amountBinding)
                        .keyboardType(.numberPad)

                    Picker("Currency", selection: $intent.currency) {
                        Text("UZS").tag("UZS")
                        Text("USD").tag("USD")
                    }

                    TextField("Title", text: $intent.title)
                }

                if intent.type == .debt {
                    Section("Debt Rules") {
                        Picker("Direction", selection: borrowerBinding) {
                            Text("You owe").tag(true)
                            Text("They owe").tag(false)
                        }
                        .pickerStyle(.segmented)

                        Picker("Mode", selection: $intent.debtMode) {
                            ForEach(DebtMode.allCases, id: \.self) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)

                        if !members.isEmpty {
                            Picker("Split", selection: $intent.debtSplitType) {
                                ForEach(SplitType.allCases, id: \.self) { split in
                                    Text(split.title).tag(split)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }

                Section("People") {
                    if !nonCurrentMembers.isEmpty {
                        if intent.type == .expense {
                            ForEach(nonCurrentMembers) { member in
                                Toggle(isOn: participantBinding(for: member.userId)) {
                                    Text(member.fullName ?? "User \(member.userId)")
                                }
                            }
                        } else {
                            Picker("Counterparty", selection: selectionBinding) {
                                Text("Select").tag(0)
                                ForEach(nonCurrentMembers) { member in
                                    Text(member.fullName ?? "User \(member.userId)").tag(member.userId)
                                }
                            }

                            infoRow(title: "Borrower", value: borrowerLabel)

                            if !debtParticipantOptions.isEmpty {
                                ForEach(debtParticipantOptions) { option in
                                    Toggle(isOn: participantBinding(for: option.id)) {
                                        Text(option.title)
                                    }
                                }
                            } else {
                                infoRow(title: "Lenders", value: "None available")
                            }
                        }
                    } else {
                        infoRow(title: "With", value: counterpartyLabel)
                    }
                }

                if intent.type == .debt && intent.debtSplitType == .custom && !selectedDebtParticipantOptions.isEmpty {
                    Section("Custom Amounts") {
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

                Section("Original Message") {
                    Text(intent.rawText)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Review")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSubmitting ? "Creating..." : "Create", action: onConfirm)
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
            get: { intent.amount == 0 ? "" : String(intent.amount) },
            set: { newValue in
                let digits = newValue.filter { $0.isNumber }
                intent.amount = Int(digits) ?? 0
            }
        )
    }

    private var borrowerBinding: Binding<Bool> {
        Binding(
            get: { intent.isBorrowerCurrentUser },
            set: { intent.isBorrowerCurrentUser = $0 }
        )
    }

    private var borrowerLabel: String {
        if intent.isBorrowerCurrentUser {
            return "You"
        }
        return counterpartyLabel
    }

    private var counterpartyLabel: String {
        intent.counterpartyName ?? "Not selected"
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
