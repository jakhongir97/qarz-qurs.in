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
    @AppStorage("preferred_pay_currency_code") private var preferredPayCurrencyCode = "DEFAULT"
    @AppStorage("supported_currency_codes") private var supportedCurrencyCodesStorage = "UZS,USD"

    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var debtsViewModel: DebtsViewModel

    @State private var kind: PairDraftKind
    @State private var title = ""
    @State private var amount = ""
    @State private var currencyCode: String = CurrencyPreferences.defaultSelection(
        preferredRaw: UserDefaults.standard.string(forKey: "preferred_pay_currency_code"),
        supportedRaw: UserDefaults.standard.string(forKey: "supported_currency_codes")
    )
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

    private var currencyOptions: [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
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
            .navigationTitle("title_quick_draft".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button_close".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: kind) { _ in
                showAdvanced = false
                splitType = .equal
            }
            .onChange(of: supportedCurrencyCodesStorage) { _ in
                ensureValidCurrency()
            }
            .onChange(of: preferredPayCurrencyCode) { _ in
                ensureValidCurrency()
            }
            .onChange(of: currencyCode) { newValue in
                preferredPayCurrencyCode = MoneyCodec.normalizedCurrencyCode(newValue) ?? "DEFAULT"
            }
            .onAppear {
                ensureValidCurrency()
            }
        }
        .keyboardToolbar()
    }

    private var pickerSection: some View {
        Picker("label_draft_kind".localized, selection: $kind) {
            ForEach(PairDraftKind.allCases, id: \.self) { type in
                Text(kindTitle(for: type)).tag(type)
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
            inputField(title: "label_title".localized, text: $title, placeholder: titlePlaceholder)
            inputField(title: "label_amount".localized, text: $amount, placeholder: "0", keyboard: .decimalPad, showCurrency: true)

            VStack(alignment: .leading, spacing: 6) {
                Text("label_currency".localized.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                currencyPicker
                    .padding(5)
                    .background(palette.surfaceAlt)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(palette.border, lineWidth: 1)
                    )
            }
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
                Text(showAdvanced ? "label_hide_options".localized : "label_more_options".localized)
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
            Text(kind == .expense ? "label_split_type".localized : "label_mode".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            Group {
                if kind == .expense {
                    Picker("label_split_type".localized, selection: $splitType) {
                        Text(SplitType.equal.title).tag(SplitType.equal)
                    }
                } else {
                    Picker("label_mode".localized, selection: $mode) {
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

                Text(kind == .expense ? "button_create_expense_draft".localized : "button_create_debt_draft".localized)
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
        case .expense: return "placeholder_dinner_taxi".localized
        case .debt: return "placeholder_borrowed_rent".localized
        }
    }

    private func kindTitle(for kind: PairDraftKind) -> String {
        switch kind {
        case .expense: return "type_expense".localized
        case .debt: return "type_debt".localized
        }
    }

    @ViewBuilder
    private var currencyPicker: some View {
        if currencyOptions.count <= 3 {
            Picker("label_currency".localized, selection: $currencyCode) {
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.segmented)
        } else {
            Picker("label_currency".localized, selection: $currencyCode) {
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .pickerStyle(.menu)
        }
    }

    private func ensureValidCurrency() {
        let options = currencyOptions
        if !options.contains(currencyCode) {
            currencyCode = CurrencyPreferences.defaultSelection(
                preferredRaw: preferredPayCurrencyCode,
                supportedRaw: supportedCurrencyCodesStorage
            )
        }
    }

    private var currencyBadge: some View {
        Text(currencyCode)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
    }

    private func inputField(title: String, text: Binding<String>, placeholder: String, keyboard: UIKeyboardType = .default, showCurrency: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title.uppercased().replacingOccurrences(of: "UZS", with: currencyCode))
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                if showCurrency {
                    currencyBadge
                }
            }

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
                splitType: .equal,
                participants: [],
                currencyCode: currencyCode
            ) {
                dismiss()
            }
        case .debt:
            if await debtsViewModel.createPairDebt(
                title: title,
                amount: amount,
                mode: mode,
                currencyCode: currencyCode
            ) {
                dismiss()
            }
        }
    }
}
