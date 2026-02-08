import SwiftUI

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
                    Section("Who Owes") {
                        Picker("Direction", selection: borrowerBinding) {
                            Text("You owe").tag(true)
                            Text("They owe").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section("People") {
                    if !availableMembers.isEmpty {
                        if intent.type == .expense {
                            ForEach(availableMembers) { member in
                                Toggle(isOn: participantBinding(for: member.userId)) {
                                    Text(member.fullName ?? "User \(member.userId)")
                                }
                            }
                        } else {
                            Picker("Person", selection: selectionBinding) {
                                Text("Select").tag(0)
                                ForEach(availableMembers) { member in
                                    Text(member.fullName ?? "User \(member.userId)").tag(member.userId)
                                }
                            }
                        }
                    } else {
                        infoRow(title: "With", value: counterpartyLabel)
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
            .onAppear { ensureDefaultParticipants() }
            .onChange(of: intent.type) { _ in ensureDefaultParticipants() }
        }
    }

    private var availableMembers: [GroupMember] {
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

    private var counterpartyLabel: String {
        intent.counterpartyName ?? "Not selected"
    }

    private var canSubmit: Bool {
        if members.isEmpty { return true }
        if intent.type == .expense {
            return availableMembers.isEmpty || !selectedParticipantIds.isEmpty
        }
        return intent.counterpartyId != nil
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
                }
            }
        )
    }

    private var selectedParticipantIds: Set<Int> {
        let allowedIds = Set(availableMembers.map { $0.userId })
        return intent.participantIds.intersection(allowedIds)
    }

    private func ensureDefaultParticipants() {
        guard intent.type == .expense, !availableMembers.isEmpty else { return }
        if selectedParticipantIds.isEmpty {
            intent.participantIds = Set(availableMembers.map { $0.userId })
        }
    }
}
