import SwiftUI
import UIKit

struct CreatePairExpenseView: View {
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var splitType: SplitType = .equal
    @State private var pairUsers: [PairUser] = []
    @State private var customShareInputs: [Int: String] = [:]
    @State private var isLoadingParticipants = false

    private var participantIds: [Int] {
        Array(Set(pairUsers.map(\.id))).sorted()
    }

    private var customSharesMatchAmount: Bool {
        guard splitType == .custom else { return true }
        guard let totalMinor = MoneyCodec.minorUnits(fromMajorString: amount), totalMinor > 0 else { return false }
        guard !participantIds.isEmpty else { return false }

        let shares = participantIds.compactMap { userId in
            customShareInputs[userId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
        }
        guard shares.count == participantIds.count else { return false }
        return shares.reduce(0, +) == totalMinor
    }

    private var isFormValid: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard let parsedAmount = MoneyCodec.minorUnits(fromMajorString: amount), parsedAmount > 0 else { return false }

        if splitType == .custom {
            guard participantIds.count == 2 else { return false }
            for userId in participantIds {
                guard let raw = customShareInputs[userId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return false
                }
            }
            return customSharesMatchAmount
        }

        return parsedAmount > 0
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 8) {
                            Text("New Expense")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.white)

                            Text("Track a shared payment")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                        }
                        .padding(.top, 20)

                        inputCard(title: "TITLE", placeholder: "Coffee", text: $title, keyboard: .default)
                        inputCard(title: "AMOUNT (UZS)", placeholder: "10.00", text: $amount, keyboard: .decimalPad)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("SPLIT TYPE")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            Picker("Split", selection: $splitType) {
                                ForEach(SplitType.allCases, id: \.self) { type in
                                    Text(type.title).tag(type)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(4)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        if splitType == .custom {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("CUSTOM SHARES")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))

                                if isLoadingParticipants {
                                    ProgressView()
                                        .tint(.white)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                } else if participantIds.isEmpty {
                                    Text("Could not load pair participants.")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.red)
                                } else {
                                    ForEach(participantIds, id: \.self) { userId in
                                        HStack(spacing: 12) {
                                            Text(displayName(for: userId))
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(.white)

                                            Spacer()

                                            TextField("0.00", text: Binding(
                                                get: { customShareInputs[userId] ?? "" },
                                                set: { customShareInputs[userId] = $0 }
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

                                Text("Shares must equal amount.")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color(hex: "8E8E93"))

                                if !customSharesMatchAmount && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text("Custom shares do not match amount.")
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

                        Button {
                            Task {
                                let customPayload: [Int: String] = splitType == .custom
                                    ? customShareInputs.filter { participantIds.contains($0.key) }
                                    : [:]

                                if await viewModel.createExpense(
                                    title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                    amount: amount,
                                    splitType: splitType,
                                    participants: participantIds,
                                    customSharesByUserId: customPayload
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
                            .frame(height: 52)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .disabled(!isFormValid || viewModel.isLoading || isLoadingParticipants)
                        .opacity(isFormValid ? 1 : 0.5)

                        Spacer()
                    }
                    .padding(24)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color(hex: "8E8E93"))
                }
            }
        }
        .task {
            guard splitType == .custom || pairUsers.isEmpty else { return }
            isLoadingParticipants = true
            pairUsers = await viewModel.fetchPairParticipants()
            isLoadingParticipants = false
        }
        .onChange(of: splitType) { newValue in
            guard newValue == .custom, pairUsers.isEmpty else { return }
            Task {
                isLoadingParticipants = true
                pairUsers = await viewModel.fetchPairParticipants()
                isLoadingParticipants = false
            }
        }
    }

    private func displayName(for userId: Int) -> String {
        if let user = pairUsers.first(where: { $0.id == userId }) {
            let trimmed = user.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? "User #\(user.id)" : trimmed
        }
        return "User #\(userId)"
    }
}

private extension CreatePairExpenseView {
    @ViewBuilder
    func inputCard(title: String, placeholder: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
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
