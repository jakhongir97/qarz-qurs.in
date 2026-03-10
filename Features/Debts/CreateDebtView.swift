import SwiftUI
import UIKit

struct CreateDebtView: View {
    private enum FocusField: Hashable {
        case title
    }

    struct DebugSeed {
        let title: String
        let mode: DebtMode
        let splitType: SplitType
        let currencyCode: String
        let perMemberAmount: String
        let selectedMemberIds: Set<Int>
        let customAmountInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            mode: DebtMode = .repayExact,
            splitType: SplitType = .equal,
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            perMemberAmount: String = "",
            selectedMemberIds: Set<Int> = [],
            customAmountInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.mode = mode
            self.splitType = splitType
            self.currencyCode = currencyCode
            self.perMemberAmount = perMemberAmount
            self.selectedMemberIds = selectedMemberIds
            self.customAmountInputs = customAmountInputs
            self.showDiscardDialog = showDiscardDialog
        }
    }

    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    let members: [GroupMember]
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var title = ""
    @State private var mode: DebtMode = .repayExact
    @State private var splitType: SplitType = .equal
    @State private var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    @State private var perMemberAmount = ""
    @State private var selectedMemberIds: Set<Int> = []
    @State private var customAmountInputs: [Int: String] = [:]
    @State private var showMemberSelection = false
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: FocusField?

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
        return MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode)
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

    private var currencyOptions: [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !perMemberAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customAmountInputs.isEmpty
    }

    init(
        groupId: Int,
        viewModel: DebtsViewModel,
        members: [GroupMember],
        autoFocusTitleField: Bool = false,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.members = members
        self.autoFocusTitleField = autoFocusTitleField
        if let debugSeed {
            _title = State(initialValue: debugSeed.title)
            _mode = State(initialValue: debugSeed.mode)
            _splitType = State(initialValue: debugSeed.splitType)
            _currencyCode = State(initialValue: debugSeed.currencyCode)
            _perMemberAmount = State(initialValue: debugSeed.perMemberAmount)
            _selectedMemberIds = State(initialValue: debugSeed.selectedMemberIds)
            _customAmountInputs = State(initialValue: debugSeed.customAmountInputs)
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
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
                                    .fill(palette.surfaceAlt)
                                    .frame(width: 64, height: 64)
                                    .overlay(
                                        Circle()
                                            .stroke(palette.border, lineWidth: 1)
                                    )
                                Image(systemName: "banknote.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(.primary)
                            }

                            Text("new_debt_draft".localized)
                                .font(.system(size: 23, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("create_debt_subtitle".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .chatCardStyle(cornerRadius: 22)

                        VStack(spacing: 14) {
                            debtField(
                                title: "title".localized,
                                placeholder: "placeholder_loan".localized,
                                text: $title,
                                isTitleField: true
                            )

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

                            VStack(alignment: .leading, spacing: 8) {
                                Text("split_type".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("split_type".localized, selection: $splitType) {
                                    ForEach(SplitType.allCases, id: \.self) { split in
                                        Text(split.title).tag(split)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_currency".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                currencyPicker
                                    .padding(4)
                                    .background(palette.surfaceAlt)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            if splitType == .equal {
                                debtField(
                                    title: "per_member_amount".localized,
                                    placeholder: "0",
                                    text: $perMemberAmount,
                                    keyboard: .decimalPad,
                                    showCurrency: true
                                )
                            }

                            Button {
                                showMemberSelection = true
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("lenders".localized)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(palette.textSecondary)
                                        Text(selectedMemberIds.isEmpty ? "select_lenders".localized : String(format: "lenders_selected_count".localized, selectedMemberIds.count))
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
                                Text("custom_amounts".localized)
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
                                Text("total_amount".localized)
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
                                .foregroundStyle(AppColors.error)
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
                            customAmountsByLenderId: customPayload,
                            currencyCode: currencyCode
                        ) {
                            dismiss()
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(AppColors.background)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 15, weight: .bold))
                            Text("create_debt_button".localized)
                                .font(.system(size: 16, weight: .bold))
                        }
                    }
                    .foregroundStyle(AppColors.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        LinearGradient(
                            colors: [AppColors.primary, AppColors.primary],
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
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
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
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .keyboardToolbar()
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
            guard autoFocusTitleField else { return }
            DispatchQueue.main.async {
                focusedField = .title
            }
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
    }

    private func displayName(for userId: Int) -> String {
        if let member = availableLenders.first(where: { $0.userId == userId }) {
            if let resolved = member.resolvedFullName {
                return resolved
            }
            return "User #\(member.userId)"
        }
        return "User #\(userId)"
    }

    private func handleDismiss() {
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func debtField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default,
        showCurrency: Bool = false,
        isTitleField: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(title.replacingOccurrences(of: "UZS", with: currencyCode))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                if showCurrency {
                    currencyBadge
                }
            }

            if isTitleField {
                TextField("", text: text, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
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
                    .focused($focusedField, equals: .title)
            } else {
                TextField("", text: text, prompt: Text(placeholder).foregroundColor(palette.textSecondary))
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
                        Text("no_members_available_title".localized)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("add_members_first".localized)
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
                                                    .fill(AppColors.primary)
                                                    .frame(width: 22, height: 22)
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(AppColors.background)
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
            .navigationTitle("select_lenders_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("done".localized) { dismiss() }
                        .disabled(selectedMemberIds.isEmpty)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func displayName(for member: GroupMember) -> String {
        if let resolved = member.resolvedFullName {
            return resolved
        }
        return String(format: "user_id_format".localized, member.userId)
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
