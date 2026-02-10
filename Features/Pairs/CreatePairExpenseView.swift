import SwiftUI

struct CreatePairExpenseView: View {
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var splitType: SplitType = .equal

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

                        VStack(alignment: .leading, spacing: 8) {
                            Text("TITLE")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            TextField("Dinner", text: $title)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("AMOUNT (UZS)")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))

                            TextField("0", text: $amount)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(AppColors.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .keyboardType(.decimalPad)
                        }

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

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            Task {
                                if await viewModel.createExpense(
                                    title: title,
                                    amount: amount,
                                    splitType: splitType,
                                    participants: []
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
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 18, weight: .bold))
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
                        .disabled(title.isEmpty || amount.isEmpty || viewModel.isLoading)
                        .opacity(title.isEmpty || amount.isEmpty ? 0.5 : 1.0)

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
    }
}
