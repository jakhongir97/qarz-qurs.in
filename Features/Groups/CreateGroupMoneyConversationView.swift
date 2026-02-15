import SwiftUI

enum GroupDraftKind: String, CaseIterable {
    case expense = "Expense"
    case debt = "Debt"
    case bundle = "Bundle"
}

struct CreateGroupMoneyConversationView: View {
    let groupId: Int
    let members: [GroupMember]
    let initialKind: GroupDraftKind

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("preferred_pay_currency_code") private var preferredPayCurrencyCode = "DEFAULT"
    @AppStorage("supported_currency_codes") private var supportedCurrencyCodesStorage = "UZS,USD"

    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var debtsViewModel: DebtsViewModel
    @StateObject private var bundlesViewModel: BundlesViewModel

    @State private var kind: GroupDraftKind
    @State private var title = ""
    @State private var amount = ""
    @State private var currencyCode: String = CurrencyPreferences.defaultSelection(
        preferredRaw: UserDefaults.standard.string(forKey: "preferred_pay_currency_code"),
        supportedRaw: UserDefaults.standard.string(forKey: "supported_currency_codes")
    )
    @State private var note = ""
    @State private var splitType: SplitType = .equal
    @State private var selectedParticipantIds: Set<Int> = []
    @State private var selectedLenderIds: Set<Int> = []
    @State private var showAdvanced = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    init(groupId: Int, members: [GroupMember], initialKind: GroupDraftKind) {
        self.groupId = groupId
        self.members = members
        self.initialKind = initialKind
        _kind = State(initialValue: initialKind)
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .group(groupId)))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .group(groupId)))
        _bundlesViewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var lenderMembers: [GroupMember] {
        members.filter { $0.userId != currentUserId }
    }

    private var isLoading: Bool {
        switch kind {
        case .expense: return expensesViewModel.isLoading
        case .debt: return debtsViewModel.isLoading
        case .bundle: return bundlesViewModel.isLoading
        }
    }

    private var errorMessage: String? {
        switch kind {
        case .expense: return expensesViewModel.errorMessage
        case .debt: return debtsViewModel.errorMessage
        case .bundle: return bundlesViewModel.errorMessage
        }
    }

    private var isValid: Bool {
        switch kind {
        case .expense:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !allExpenseParticipantIds.isEmpty
        case .debt:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !selectedLenderIds.isEmpty
        case .bundle:
            return !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var currencyOptions: [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
    }

    private var allExpenseParticipantIds: [Int] {
        var ids = selectedParticipantIds
        if let currentUserId {
            ids.insert(currentUserId)
        }
        return Array(ids)
    }

    private var supportsAdvancedOptions: Bool {
        kind == .expense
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
                            memberSection
                            if supportsAdvancedOptions {
                                advancedToggle
                                if showAdvanced {
                                    advancedSection
                                }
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
            ForEach(GroupDraftKind.allCases, id: \.self) { type in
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
            inputField(title: "label_title".localized, text: $title, placeholder: titlePlaceholder)

            if kind != .bundle {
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
            } else {
                inputField(title: "label_note_optional".localized, text: $note, placeholder: "placeholder_add_context".localized)
            }
        }
        .padding(12)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var memberSection: some View {
        switch kind {
        case .expense:
            VStack(alignment: .leading, spacing: 8) {
                Text("label_tag_people".localized)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        memberChip(
                            title: "label_you".localized,
                            isSelected: true,
                            isDisabled: true,
                            action: {}
                        )

                        ForEach(members) { member in
                            if member.userId != currentUserId {
                                memberChip(
                                    title: memberDisplayName(member),
                                    isSelected: selectedParticipantIds.contains(member.userId),
                                    isDisabled: false,
                                    action: { toggleSelection(member.userId, in: $selectedParticipantIds) }
                                )
                            }
                        }
                    }
                }
            }
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        case .debt:
            VStack(alignment: .leading, spacing: 8) {
                Text("label_tag_lenders".localized)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(lenderMembers) { member in
                            memberChip(
                                title: memberDisplayName(member),
                                isSelected: selectedLenderIds.contains(member.userId),
                                isDisabled: false,
                                action: { toggleSelection(member.userId, in: $selectedLenderIds) }
                            )
                        }
                    }
                }
            }
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        case .bundle:
            EmptyView()
        }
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
            Text("label_split_type".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            Picker("label_split_type".localized, selection: $splitType) {
                Text(SplitType.equal.title).tag(SplitType.equal)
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

                Text(submitTitle)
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
        case .bundle: return "placeholder_trip_event".localized
        }
    }

    private var submitTitle: String {
        switch kind {
        case .expense: return "button_create_expense_draft".localized
        case .debt: return "button_create_debt_draft".localized
        case .bundle: return "button_create_bundle_draft".localized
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

    private func memberChip(title: String, isSelected: Bool, isDisabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? .black : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? Color.white : palette.surfaceAlt)
                .clipShape(Capsule())
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.8 : 1)
    }

    private func toggleSelection(_ id: Int, in set: Binding<Set<Int>>) {
        if set.wrappedValue.contains(id) {
            set.wrappedValue.remove(id)
        } else {
            set.wrappedValue.insert(id)
        }
    }

    private func memberDisplayName(_ member: GroupMember) -> String {
        if let name = member.fullName, !name.isEmpty {
            return name
        }
        return "User #\(member.userId)"
    }

    private func submitDraft() async {
        switch kind {
        case .expense:
            if await expensesViewModel.createExpense(
                title: title,
                amount: amount,
                splitType: .equal,
                participants: allExpenseParticipantIds,
                currencyCode: currencyCode
            ) {
                dismiss()
            }
        case .debt:
            guard let borrowerId = currentUserId else { return }
            if await debtsViewModel.createDebt(
                title: title,
                amount: amount,
                borrowerId: borrowerId,
                lenderIds: Array(selectedLenderIds),
                mode: .repayExact,
                splitType: .equal,
                currencyCode: currencyCode
            ) {
                dismiss()
            }
        case .bundle:
            if await bundlesViewModel.createBundle(title: title, note: note) {
                dismiss()
            }
        }
    }
}
