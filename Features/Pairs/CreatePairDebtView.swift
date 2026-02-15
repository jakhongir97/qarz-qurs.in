import SwiftUI

struct CreatePairDebtView: View {
    @ObservedObject var viewModel: DebtsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var title = ""
    @State private var amount = ""
    @State private var currencyCode = "UZS"
    @State private var mode: DebtMode = .repayExact

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (MoneyCodec.minorUnits(fromMajorString: amount) ?? 0) > 0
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
                                    .fill(Color(hex: "3B82F6").opacity(0.2))
                                    .frame(width: 64, height: 64)
                                Image(systemName: "banknote.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(Color(hex: "3B82F6"))
                            }

                            Text("new_debt_draft".localized)
                                .font(.system(size: 23, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("subtitle_pair_create_debt".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .chatCardStyle(cornerRadius: 22)

                        VStack(spacing: 14) {
                            pairDraftField(
                                title: "title".localized,
                                placeholder: "placeholder_borrowed_rent".localized,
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
                                Text("mode".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("mode".localized, selection: $mode) {
                                    ForEach(DebtMode.allCases, id: \.self) { option in
                                        Text(option.title).tag(option)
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
                        if await viewModel.createPairDebt(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: amount,
                            mode: mode,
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
                            Text("create_debt_button".localized)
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
            .navigationTitle("new_debt_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .keyboardToolbar()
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
