import SwiftUI
import UIKit

struct CreateDebtView: View {
    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    let members: [GroupMember]
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState

    @State private var title: String = ""
    @State private var mode: DebtMode = .repayExact
    @State private var splitType: SplitType = .equal
    @State private var perMemberAmount: String = ""
    @State private var selectedMemberIds: Set<Int> = []
    @State private var customAmountInputs: [Int: String] = [:]
    @State private var showMemberSelection = false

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
                AppColors.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 28) {
                        VStack(spacing: 8) {
                            Text("Create Debt")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.white)

                            Text("Create draft, finalize, then collect targeted payments")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                        }
                        .padding(.top, 20)

                        inputCard(
                            title: "TITLE",
                            placeholder: "Loan for trip",
                            text: $title,
                            keyboard: .default
                        )

                        VStack(alignment: .leading, spacing: 10) {
                            Text("MODE")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            Picker("Mode", selection: $mode) {
                                ForEach(DebtMode.allCases, id: \.self) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(4)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("SPLIT TYPE")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            Picker("Split Type", selection: $splitType) {
                                ForEach(SplitType.allCases, id: \.self) { split in
                                    Text(split.title).tag(split)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(4)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        if splitType == .equal {
                            inputCard(
                                title: "PER MEMBER AMOUNT (UZS)",
                                placeholder: "12.55",
                                text: $perMemberAmount,
                                keyboard: .decimalPad
                            )
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("LENDERS")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            Button {
                                showMemberSelection = true
                            } label: {
                                HStack {
                                    if selectedMemberIds.isEmpty {
                                        Text("Select lenders")
                                            .foregroundStyle(.white.opacity(0.35))
                                    } else {
                                        Text("\(selectedMemberIds.count) lender(s) selected")
                                            .foregroundStyle(.white)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Color(hex: "8E8E93"))
                                }
                                .font(.system(size: 17, weight: .medium))
                                .padding(18)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }

                        if splitType == .custom, !selectedMemberIds.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("CUSTOM AMOUNTS")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))

                                ForEach(Array(selectedMemberIds).sorted(), id: \.self) { userId in
                                    HStack {
                                        Text(displayName(for: userId))
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(.white)

                                        Spacer()

                                        TextField("0.00", text: Binding(
                                            get: { customAmountInputs[userId] ?? "" },
                                            set: { customAmountInputs[userId] = $0 }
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
                            }
                        }

                        if let totalAmountPreviewText {
                            HStack {
                                Text("Total")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                Spacer()
                                Text(totalAmountPreviewText)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .padding(16)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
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
                                    .tint(.black)
                            } else {
                                Text("Create Debt")
                                    .font(.system(size: 16, weight: .bold))
                            }
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(!isFormValid || viewModel.isLoading)
                    .opacity(isFormValid ? 1 : 0.55)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 20)
                }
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
        }
    }

    private func displayName(for userId: Int) -> String {
        if let member = availableLenders.first(where: { $0.userId == userId }) {
            return member.fullName?.isEmpty == false ? member.fullName! : "User #\(member.userId)"
        }
        return "User #\(userId)"
    }
}

private extension CreateDebtView {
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

struct SelectLendersView: View {
    let members: [GroupMember]
    @Binding var selectedMemberIds: Set<Int>
    @Binding var customAmountInputs: [Int: String]
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    if members.isEmpty {
                        ContentUnavailableView {
                            Label("No Members", systemImage: "person.2")
                        } description: {
                            Text("Add members to the group first")
                        }
                        .foregroundStyle(.white)
                    } else {
                        ScrollView {
                            VStack(spacing: 12) {
                                ForEach(members) { member in
                                    Button {
                                        if selectedMemberIds.contains(member.userId) {
                                            selectedMemberIds.remove(member.userId)
                                            customAmountInputs.removeValue(forKey: member.userId)
                                        } else {
                                            selectedMemberIds.insert(member.userId)
                                        }
                                    } label: {
                                        HStack {
                                            Circle()
                                                .fill(AppColors.surface)
                                                .frame(width: 44, height: 44)
                                                .overlay(
                                                    Text(String(member.userId))
                                                        .font(.system(size: 16, weight: .bold))
                                                        .foregroundStyle(.white)
                                                )

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(member.fullName?.isEmpty == false ? member.fullName! : "User #\(member.userId)")
                                                    .font(.system(size: 16, weight: .semibold))
                                                    .foregroundStyle(.white)

                                                Text(member.role.title)
                                                    .font(.system(size: 13))
                                                    .foregroundStyle(Color(hex: "8E8E93"))
                                            }

                                            Spacer()

                                            if selectedMemberIds.contains(member.userId) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 24))
                                                    .foregroundStyle(.white)
                                            } else {
                                                Circle()
                                                    .stroke(Color(hex: "8E8E93"), lineWidth: 2)
                                                    .frame(width: 24, height: 24)
                                            }
                                        }
                                        .padding(16)
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                    }
                                }
                            }
                            .padding(24)
                        }
                    }
                }
            }
            .navigationTitle("Select Lenders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                    .disabled(selectedMemberIds.isEmpty)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color(hex: "8E8E93"))
                }
            }
        }
    }
}
