import SwiftUI

struct CreatePairExpenseView: View {
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var title = ""
    @State private var amount = ""
    @State private var currencyCode = "UZS"
    @State private var splitType: SplitType = .equal
    @State private var pairUsers: [PairUser] = []
    @State private var customShareInputs: [Int: String] = [:]
    @State private var isLoadingParticipants = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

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

        return true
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
                                    .fill(Color(hex: "10B981").opacity(0.18))
                                    .frame(width: 64, height: 64)
                                Image(systemName: "cart.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(Color(hex: "10B981"))
                            }

                            Text("new_expense_draft".localized)
                                .font(.system(size: 23, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("subtitle_pair_create_expense".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .chatCardStyle(cornerRadius: 22)

                        VStack(spacing: 14) {
                            pairDraftField(
                                title: "title".localized,
                                placeholder: "placeholder_dinner".localized,
                                text: $title
                            )

                            pairDraftField(
                                title: "label_amount_uzs".localized,
                                placeholder: "0",
                                text: $amount,
                                keyboard: .decimalPad
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_currency".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("label_currency".localized, selection: $currencyCode) {
                                    Text("UZS").tag("UZS")
                                    Text("USD").tag("USD")
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("split_type".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("split_type".localized, selection: $splitType) {
                                    ForEach(SplitType.allCases, id: \.self) { type in
                                        Text(type.title).tag(type)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        .padding(16)
                        .chatCardStyle(cornerRadius: 22)

                        if splitType == .custom {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("custom_shares".localized)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.primary)

                                if isLoadingParticipants {
                                    HStack(spacing: 10) {
                                        ProgressView()
                                            .tint(.primary)
                                        Text("loading_members".localized)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                } else if participantIds.isEmpty {
                                    Text("error_load_participants".localized)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.red)
                                } else {
                                    ForEach(participantIds, id: \.self) { userId in
                                        HStack(spacing: 10) {
                                            Text(displayName(for: userId))
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Spacer()
                                            TextField("0", text: Binding(
                                                get: { customShareInputs[userId] ?? "" },
                                                set: { customShareInputs[userId] = $0 }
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

                                if !customSharesMatchAmount && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text("custom_shares_total_mismatch".localized)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.red)
                                }
                            }
                            .padding(16)
                            .chatCardStyle(cornerRadius: 20)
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
                        let customPayload: [Int: String] = splitType == .custom
                            ? customShareInputs.filter { participantIds.contains($0.key) }
                            : [:]

                        if await viewModel.createExpense(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: amount,
                            splitType: splitType,
                            participants: participantIds,
                            customSharesByUserId: customPayload,
                            currencyCode: currencyCode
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
                            Text("create_expense_button".localized)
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
                .disabled(!isFormValid || viewModel.isLoading || isLoadingParticipants)
                .opacity(isFormValid ? 1 : 0.55)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .navigationTitle("new_expense_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .keyboardToolbar()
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
            return trimmed.isEmpty ? String(format: "user_id_format".localized, user.id) : trimmed
        }
        return String(format: "user_id_format".localized, userId)
    }

    private func pairDraftField(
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
