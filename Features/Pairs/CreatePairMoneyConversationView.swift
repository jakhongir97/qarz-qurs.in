import SwiftUI

enum PairDraftKind: String, CaseIterable {
    case expense = "Expense"
    case debt = "Debt"
}

struct CreatePairMoneyConversationView: View {
    let pairId: Int
    let initialKind: PairDraftKind

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var debtsViewModel: DebtsViewModel

    @State private var kind: PairDraftKind
    @State private var title = ""
    @State private var amount = ""
    @State private var splitType: SplitType = .equal
    @State private var mode: DebtMode = .repayExact
    @State private var showAdvanced = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    init(pairId: Int, initialKind: PairDraftKind) {
        self.pairId = pairId
        self.initialKind = initialKind
        _kind = State(initialValue: initialKind)
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .pair(pairId)))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .pair(pairId)))
    }

    private var isLoading: Bool {
        switch kind {
        case .expense: return expensesViewModel.isLoading
        case .debt: return debtsViewModel.isLoading
        }
    }

    private var errorMessage: String? {
        switch kind {
        case .expense: return expensesViewModel.errorMessage
        case .debt: return debtsViewModel.errorMessage
        }
    }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                VStack(spacing: 12) {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 12) {
                            pickerSection
                            formSection
                            advancedToggle
                            if showAdvanced {
                                advancedSection
                            }

                            if let errorMessage, !errorMessage.isEmpty {
                                Text(errorMessage)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }

                    submitButton
                }
                .padding(14)
            }
            .navigationTitle("Quick Draft")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: kind) { _ in
                showAdvanced = false
            }
        }
        .keyboardToolbar()
    }

    private var pickerSection: some View {
        Picker("Draft kind", selection: $kind) {
            ForEach(PairDraftKind.allCases, id: \.self) { type in
                Text(type.rawValue).tag(type)
            }
        }
        .pickerStyle(.segmented)
        .padding(5)
        .background(palette.surfaceAlt)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    private var formSection: some View {
        VStack(spacing: 10) {
            inputField(title: "Title", text: $title, placeholder: titlePlaceholder)
            inputField(title: "Amount (UZS)", text: $amount, placeholder: "0", keyboard: .decimalPad)
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var advancedToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                showAdvanced.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .semibold))
                Text(showAdvanced ? "Hide Options" : "More Options")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Image(systemName: showAdvanced ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var advancedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(kind == .expense ? "Split Type" : "Debt Mode")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            Group {
                if kind == .expense {
                    Picker("Split Type", selection: $splitType) {
                        ForEach(SplitType.allCases, id: \.self) { type in
                            Text(type.title).tag(type)
                        }
                    }
                } else {
                    Picker("Debt Mode", selection: $mode) {
                        ForEach(DebtMode.allCases, id: \.self) { type in
                            Text(type.title).tag(type)
                        }
                    }
                }
            }
            .pickerStyle(.segmented)
            .padding(5)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var submitButton: some View {
        Button {
            Task { await submitDraft() }
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(.black)
                } else {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 13, weight: .bold))
                }

                Text(kind == .expense ? "Create Expense Draft" : "Create Debt Draft")
                    .font(.system(size: 15, weight: .bold))
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(!isValid || isLoading)
        .opacity(isValid ? 1 : 0.5)
    }

    private var titlePlaceholder: String {
        switch kind {
        case .expense: return "Dinner, taxi, groceries"
        case .debt: return "Borrowed for rent"
        }
    }

    private func inputField(title: String, text: Binding<String>, placeholder: String, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            TextField(placeholder, text: text)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
                .keyboardType(keyboard)
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func submitDraft() async {
        switch kind {
        case .expense:
            if await expensesViewModel.createExpense(
                title: title,
                amount: amount,
                splitType: splitType,
                participants: []
            ) {
                dismiss()
            }
        case .debt:
            if await debtsViewModel.createPairDebt(
                title: title,
                amount: amount,
                mode: mode
            ) {
                dismiss()
            }
        }
    }
}
