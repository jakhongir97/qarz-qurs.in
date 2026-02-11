import SwiftUI
import UIKit

struct CreateExpenseView: View {
    let groupId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    var members: [GroupMember] = []
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState

    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var splitType: SplitType = .equal
    @State private var selectedMemberIds: Set<Int> = []
    @State private var customShareInputs: [Int: String] = [:]
    @State private var loadedMembers: [GroupMember] = []
    @State private var isLoadingMembers = false
    @State private var membersLoadError: String?

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var effectiveMembers: [GroupMember] {
        loadedMembers.isEmpty ? members : loadedMembers
    }

    private var selectableMembers: [GroupMember] {
        effectiveMembers.filter { $0.userId != currentUserId }
    }

    private var participantIds: [Int] {
        var ids = selectedMemberIds
        if let currentUserId {
            ids.insert(currentUserId)
        }
        return Array(ids).sorted()
    }

    private var customShareTotalsMatch: Bool {
        guard splitType == .custom else { return true }
        guard let plannedAmountMinor = MoneyCodec.minorUnits(fromMajorString: amount), plannedAmountMinor > 0 else {
            return false
        }

        let parsedShares: [Int] = participantIds.compactMap { participantId in
            guard let raw = customShareInputs[participantId] else { return nil }
            return MoneyCodec.minorUnits(fromMajorString: raw)
        }

        guard parsedShares.count == participantIds.count else { return false }
        return parsedShares.reduce(0, +) == plannedAmountMinor
    }

    private var isFormValid: Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return false }
        guard let plannedAmountMinor = MoneyCodec.minorUnits(fromMajorString: amount), plannedAmountMinor > 0 else { return false }
        guard !selectedMemberIds.isEmpty else { return false }

        if splitType == .custom {
            for participantId in participantIds {
                guard let raw = customShareInputs[participantId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return false
                }
            }
            return customShareTotalsMatch
        }

        return plannedAmountMinor > 0
    }

    var body: some View {
        ZStack {
            AppColors.backgroundDark.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Text("New Expense")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)

                        Text("Create draft, finalize, then collect targeted payments")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color(hex: "8E8E93"))
                    }
                    .padding(.top, 20)

                    inputCard(
                        title: "TITLE",
                        placeholder: "Dinner",
                        text: $title,
                        keyboard: .default
                    )

                    inputCard(
                        title: "PLANNED AMOUNT (UZS)",
                        placeholder: "12.00",
                        text: $amount,
                        keyboard: .decimalPad
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text("SPLIT TYPE")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: "8E8E93"))

                        Picker("Split Type", selection: $splitType) {
                            ForEach(SplitType.allCases, id: \.self) { type in
                                Text(type.title).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(4)
                        .background(AppColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("PARTICIPANTS")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: "8E8E93"))

                        MemberToggleRow(
                            initials: "ME",
                            name: "You",
                            isSelected: true,
                            color: .white,
                            textColor: .black
                        )

                        if isLoadingMembers && selectableMembers.isEmpty {
                            ProgressView()
                                .tint(.white)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 4)
                        } else if selectableMembers.isEmpty {
                            Text("No other group members available.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                                .padding(.vertical, 4)
                        } else {
                            ForEach(selectableMembers) { member in
                                let displayName = member.fullName?.isEmpty == false ? member.fullName! : "User \(member.userId)"
                                MemberToggleRow(
                                    initials: initials(from: displayName),
                                    name: displayName,
                                    isSelected: selectedMemberIds.contains(member.userId),
                                    color: Color(hex: "27272a"),
                                    textColor: .white
                                )
                                .onTapGesture {
                                    if selectedMemberIds.contains(member.userId) {
                                        selectedMemberIds.remove(member.userId)
                                        customShareInputs.removeValue(forKey: member.userId)
                                    } else {
                                        selectedMemberIds.insert(member.userId)
                                    }
                                }
                            }
                        }

                        if let membersLoadError {
                            Text(membersLoadError)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.red)
                        }
                    }

                    if splitType == .custom {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("CUSTOM SHARES")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            ForEach(participantIds, id: \.self) { participantId in
                                HStack(spacing: 12) {
                                    Text(participantName(for: participantId))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)

                                    Spacer()

                                    TextField("0.00", text: Binding(
                                        get: { customShareInputs[participantId] ?? "" },
                                        set: { customShareInputs[participantId] = $0 }
                                    ))
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.white)
                                    .multilineTextAlignment(.trailing)
                                    .keyboardType(.decimalPad)
                                    .frame(width: 120)
                                }
                                .padding(14)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }

                            Text("Shares must equal planned amount.")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))

                            if !customShareTotalsMatch && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text("Custom shares do not match planned amount.")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.red)
                            }
                        }
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 120)
            }

            VStack {
                Spacer()
                Button {
                    Task {
                        let sharePayload: [Int: String] = splitType == .custom
                            ? customShareInputs.filter { participantIds.contains($0.key) }
                            : [:]

                        if await viewModel.createExpense(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: amount,
                            splitType: splitType,
                            participants: participantIds,
                            customSharesByUserId: sharePayload
                        ) {
                            dismiss()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(.black)
                        } else {
                            Text("Create Expense")
                                .font(.system(size: 16, weight: .bold))
                        }
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(color: .white.opacity(0.1), radius: 16, x: 0, y: 6)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
                .disabled(!isFormValid || viewModel.isLoading)
                .opacity(isFormValid ? 1 : 0.55)
            }
        }
        .navigationTitle("New Expense")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .foregroundStyle(.white)
            }
        }
        .task {
            await loadMembersIfNeeded()
        }
    }

    private func participantName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "You"
        }
        if let member = selectableMembers.first(where: { $0.userId == userId }) {
            return member.fullName?.isEmpty == false ? member.fullName! : "User \(member.userId)"
        }
        return "User \(userId)"
    }

    private func loadMembersIfNeeded() async {
        guard members.isEmpty else { return }
        guard loadedMembers.isEmpty else { return }

        isLoadingMembers = true
        membersLoadError = nil
        defer { isLoadingMembers = false }

        do {
            let response: GroupMemberListResponse = try await APIClient.shared.request(.groupMembers(groupId: groupId))
            loadedMembers = response.data
        } catch {
            membersLoadError = "Could not load group members."
        }
    }
}

private extension CreateExpenseView {
    @ViewBuilder
    func inputCard(
        title: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Color(hex: "8E8E93"))

            TextField("", text: text, prompt: Text(placeholder).foregroundColor(.white.opacity(0.35)))
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
                .padding(18)
                .background(AppColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .keyboardType(keyboard)
        }
    }
}

struct MemberToggleRow: View {
    let initials: String
    let name: String
    let isSelected: Bool
    let color: Color
    let textColor: Color

    var body: some View {
        HStack {
            HStack(spacing: 16) {
                Circle()
                    .fill(color)
                    .frame(width: 40, height: 40)
                    .overlay(
                        Text(initials)
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(textColor)
                    )

                Text(name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }

            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.gray, lineWidth: 2)
                    .frame(width: 24, height: 24)

                if isSelected {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white)
                        .frame(width: 24, height: 24)

                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(.black)
                }
            }
        }
        .padding(16)
        .background(AppColors.surfaceHighlight)
        .cornerRadius(20)
    }
}

private func initials(from name: String) -> String {
    let words = name.split(separator: " ")
    if let first = words.first?.first {
        if words.count > 1, let second = words.last?.first {
            return "\(first)\(second)".uppercased()
        }
        return String(first).uppercased()
    }
    return "?"
}
