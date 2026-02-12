import SwiftUI
import UIKit

struct CreateDebtView: View {
    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    let members: [GroupMember]
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    @State private var title = ""
    @State private var mode: DebtMode = .repayExact
    @State private var splitType: SplitType = .equal
    @State private var perMemberAmount = ""
    @State private var selectedMemberIds: Set<Int> = []
    @State private var customAmountInputs: [Int: String] = [:]
    @State private var showMemberSelection = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var availableLenders: [GroupMember] {
        members.filter { $0.userId != appState.currentUser?.id }
    }

    private var customTotalAmount: Int {
        selectedMemberIds.reduce(0) { partial, userId in
            let amountMinor = customAmountInputs[userId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) } ?? 0
            return partial + max(amountMinor, 0)
        }
    }

    private var totalAmountPreviewText: String? {
        guard let amountMinor = totalAmountForRequestMinor else { return nil }
        return MoneyCodec.currencyString(fromMinorUnits: amountMinor)
    }

    private var totalAmountForRequestMinor: Int? {
        switch splitType {
        case .equal:
            guard let perMemberMinor = MoneyCodec.minorUnits(fromMajorString: perMemberAmount), perMemberMinor > 0 else {
                return nil
            }
            return perMemberMinor * selectedMemberIds.count
        case .custom:
            guard !selectedMemberIds.isEmpty else { return nil }
            for userId in selectedMemberIds {
                guard let raw = customAmountInputs[userId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return nil
                }
            }
            return customTotalAmount > 0 ? customTotalAmount : nil
        }
    }

    private var isFormValid: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard !selectedMemberIds.isEmpty else { return false }
        return totalAmountForRequestMinor != nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "F59E0B").opacity(0.2))
                                    .frame(width: 64, height: 64)
                                Image(systemName: "banknote.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(Color(hex: "F59E0B"))
                            }

                            Text("New Debt Draft")
                                .font(.system(size: 23, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("Create a group debt and select lenders.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .chatCardStyle(cornerRadius: 22)

                        VStack(spacing: 14) {
                            debtField(
                                title: "Title",
                                placeholder: "Loan for trip",
                                text: $title
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Mode")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("Mode", selection: $mode) {
                                    ForEach(DebtMode.allCases, id: \.self) { option in
                                        Text(option.title).tag(option)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Split Type")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("Split Type", selection: $splitType) {
                                    ForEach(SplitType.allCases, id: \.self) { split in
                                        Text(split.title).tag(split)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            if splitType == .equal {
                                debtField(
                                    title: "Per Member Amount (UZS)",
                                    placeholder: "0",
                                    text: $perMemberAmount,
                                    keyboard: .decimalPad
                                )
                            }

                            Button {
                                showMemberSelection = true
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Lenders")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(palette.textSecondary)
                                        Text(selectedMemberIds.isEmpty ? "Select lenders" : "\(selectedMemberIds.count) selected")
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
                        .padding(16)
                        .chatCardStyle(cornerRadius: 22)

                        if splitType == .custom, !selectedMemberIds.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Custom Amounts")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.primary)

                                ForEach(Array(selectedMemberIds).sorted(), id: \.self) { userId in
                                    HStack {
                                        Text(displayName(for: userId))
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        TextField("0", text: Binding(
                                            get: { customAmountInputs[userId] ?? "" },
                                            set: { customAmountInputs[userId] = $0 }
                                        ))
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
                            .padding(16)
                            .chatCardStyle(cornerRadius: 20)
                        }

                        if let totalAmountPreviewText {
                            HStack {
                                Text("Total Amount")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)
                                Spacer()
                                Text(totalAmountPreviewText)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(14)
                            .chatCardStyle(cornerRadius: 16)
                        }

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            Text(error)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .chatCardStyle(cornerRadius: 16)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 100)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button {
                    Task {
                        guard let borrowerId = appState.currentUser?.id,
                              let totalMinor = totalAmountForRequestMinor else { return }

                        let totalAmountMajor = MoneyCodec.decimalString(fromMinorUnits: totalMinor)
                        let customPayload: [Int: String] = splitType == .custom
                            ? customAmountInputs.filter { selectedMemberIds.contains($0.key) }
                            : [:]

                        if await viewModel.createDebt(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: totalAmountMajor,
                            borrowerId: borrowerId,
                            lenderIds: Array(selectedMemberIds).sorted(),
                            mode: mode,
                            splitType: splitType,
                            customAmountsByLenderId: customPayload
                        ) {
                            dismiss()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 15, weight: .bold))
                            Text("Create Debt")
                                .font(.system(size: 16, weight: .bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(!isFormValid || viewModel.isLoading)
                .opacity(isFormValid ? 1 : 0.55)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .navigationTitle("New Debt")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showMemberSelection) {
                SelectLendersView(
                    members: availableLenders,
                    selectedMemberIds: $selectedMemberIds,
                    customAmountInputs: $customAmountInputs
                )
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .keyboardToolbar()
    }

    private func displayName(for userId: Int) -> String {
        if let member = availableLenders.first(where: { $0.userId == userId }) {
            let trimmed = member.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? "User #\(member.userId)" : trimmed
        }
        return "User #\(userId)"
    }

    private func debtField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textSecondary)

            TextField("", text: text, prompt: Text(placeholder).foregroundStyle(palette.textSecondary))
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
                .keyboardType(keyboard)
        }
    }
}

struct SelectLendersView: View {
    let members: [GroupMember]
    @Binding var selectedMemberIds: Set<Int>
    @Binding var customAmountInputs: [Int: String]
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if members.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "person.2.slash")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                        Text("No members available")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("Add members to the group first.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .chatCardStyle(cornerRadius: 20)
                    .padding(.horizontal, 16)
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 10) {
                            ForEach(members) { member in
                                Button {
                                    if selectedMemberIds.contains(member.userId) {
                                        selectedMemberIds.remove(member.userId)
                                        customAmountInputs.removeValue(forKey: member.userId)
                                    } else {
                                        selectedMemberIds.insert(member.userId)
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(palette.surfaceAlt)
                                            .frame(width: 38, height: 38)
                                            .overlay(
                                                Text(initials(for: member))
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundStyle(.primary)
                                            )

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(displayName(for: member))
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Text(member.role.title)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(palette.textSecondary)
                                        }

                                        Spacer()

                                        ZStack {
                                            Circle()
                                                .stroke(palette.border, lineWidth: 1.5)
                                                .frame(width: 22, height: 22)

                                            if selectedMemberIds.contains(member.userId) {
                                                Circle()
                                                    .fill(Color(hex: "3B82F6"))
                                                    .frame(width: 22, height: 22)
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                    }
                                    .padding(12)
                                    .chatCardStyle(cornerRadius: 16)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle("Select Lenders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .disabled(selectedMemberIds.isEmpty)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func displayName(for member: GroupMember) -> String {
        let trimmed = member.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "User #\(member.userId)" : trimmed
    }

    private func initials(for member: GroupMember) -> String {
        let words = displayName(for: member).split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}
