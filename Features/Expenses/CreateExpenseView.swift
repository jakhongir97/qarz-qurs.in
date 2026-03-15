import SwiftUI
import UIKit

struct CreateExpenseView: View {
    private enum FocusField: Hashable {
        case title
    }

    struct DebugSeed {
        let title: String
        let amount: String
        let currencyCode: String
        let splitType: SplitType
        let selectedMemberIds: Set<Int>
        let customShareInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            amount: String = "",
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            splitType: SplitType = .equal,
            selectedMemberIds: Set<Int> = [],
            customShareInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.amount = amount
            self.currencyCode = currencyCode
            self.splitType = splitType
            self.selectedMemberIds = selectedMemberIds
            self.customShareInputs = customShareInputs
            self.showDiscardDialog = showDiscardDialog
        }
    }

    let groupId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    var members: [GroupMember] = []
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var title = ""
    @State private var amount = ""
    @State private var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    @State private var splitType: SplitType = .equal
    @State private var selectedMemberIds: Set<Int> = []
    @State private var customShareInputs: [Int: String] = [:]
    @State private var loadedMembers: [GroupMember] = []
    @State private var isLoadingMembers = false
    @State private var membersLoadError: String?
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: FocusField?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var effectiveMembers: [GroupMember] {
        loadedMembers.isEmpty ? members : loadedMembers
    }

    private var selectableMembers: [GroupMember] {
        effectiveMembers.filter { $0.userId != currentUserId }
    }

    private var participantIds: [Int] {
        var ids = selectedMemberIds
        if let currentUserId {
            ids.insert(currentUserId)
        }
        return Array(ids).sorted()
    }

    private var customShareTotalsMatch: Bool {
        guard splitType == .custom else { return true }
        guard let plannedAmountMinor = MoneyCodec.minorUnits(fromMajorString: amount), plannedAmountMinor > 0 else {
            return false
        }

        let parsedShares: [Int] = participantIds.compactMap { participantId in
            guard let raw = customShareInputs[participantId] else { return nil }
            return MoneyCodec.minorUnits(fromMajorString: raw)
        }

        guard parsedShares.count == participantIds.count else { return false }
        return parsedShares.reduce(0, +) == plannedAmountMinor
    }

    private var isFormValid: Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return false }
        guard let plannedAmountMinor = MoneyCodec.minorUnits(fromMajorString: amount), plannedAmountMinor > 0 else { return false }
        guard !selectedMemberIds.isEmpty else { return false }

        if splitType == .custom {
            for participantId in participantIds {
                guard let raw = customShareInputs[participantId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return false
                }
            }
            return customShareTotalsMatch
        }

        return plannedAmountMinor > 0
    }

    private var currencyOptions: [String] {
        CurrencyPreferences.parseSupportedCodes(supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customShareInputs.isEmpty
    }

    init(
        groupId: Int,
        viewModel: ExpensesViewModel,
        members: [GroupMember] = [],
        autoFocusTitleField: Bool = false,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.members = members
        self.autoFocusTitleField = autoFocusTitleField
        if let debugSeed {
            _title = State(initialValue: debugSeed.title)
            _amount = State(initialValue: debugSeed.amount)
            _currencyCode = State(initialValue: debugSeed.currencyCode)
            _splitType = State(initialValue: debugSeed.splitType)
            _selectedMemberIds = State(initialValue: debugSeed.selectedMemberIds)
            _customShareInputs = State(initialValue: debugSeed.customShareInputs)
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
                                Image(systemName: "cart.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(.primary)
                            }

                            Text("new_expense_draft".localized)
                                .font(.system(size: 23, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("create_expense_subtitle".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .chatCardStyle(cornerRadius: 22)

                        VStack(spacing: 14) {
                            expenseField(
                                title: "title".localized,
                                placeholder: "placeholder_dinner".localized,
                                text: $title,
                                isTitleField: true
                            )

                            expenseField(
                                title: "planned_amount".localized,
                                placeholder: "0",
                                text: $amount,
                                keyboard: .decimalPad,
                                showCurrency: true
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                Text("label_currency".localized)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                currencyPicker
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

                        VStack(alignment: .leading, spacing: 10) {
                            Text("participants".localized)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.primary)

                            DraftMemberToggleRow(
                                initials: "ME",
                                name: "you".localized,
                                subtitle: "always_included".localized,
                                isSelected: true,
                                isLocked: true
                            )

                            if isLoadingMembers && selectableMembers.isEmpty {
                                HStack(spacing: 10) {
                                    ProgressView()
                                        .tint(.primary)
                                    Text("loading_members".localized)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(palette.textSecondary)
                                }
                                .padding(.vertical, 4)
                            } else if selectableMembers.isEmpty {
                                Text("no_members_available".localized)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach(selectableMembers) { member in
                                    let displayName = memberName(member)

                                    DraftMemberToggleRow(
                                        initials: initials(from: displayName),
                                        name: displayName,
                                        subtitle: member.role.title,
                                        isSelected: selectedMemberIds.contains(member.userId),
                                        isLocked: false
                                    )
                                    .onTapGesture {
                                        if selectedMemberIds.contains(member.userId) {
                                            selectedMemberIds.remove(member.userId)
                                            customShareInputs.removeValue(forKey: member.userId)
                                        } else {
                                            selectedMemberIds.insert(member.userId)
                                        }
                                    }
                                }
                            }

                            if let membersLoadError {
                                Text(membersLoadError)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppColors.error)
                            }
                        }
                        .padding(16)
                        .chatCardStyle(cornerRadius: 20)

                        if splitType == .custom {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("custom_shares".localized)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.primary)

                                ForEach(participantIds, id: \.self) { participantId in
                                    HStack(spacing: 8) {
                                        Text(participantName(for: participantId))
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        TextField("0", text: Binding(
                                            get: { customShareInputs[participantId] ?? "" },
                                            set: { customShareInputs[participantId] = $0 }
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

                                if !customShareTotalsMatch && !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text("error_custom_shares_total".localized)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(AppColors.error)
                                }
                            }
                            .padding(16)
                            .chatCardStyle(cornerRadius: 20)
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
                        let sharePayload: [Int: String] = splitType == .custom
                            ? customShareInputs.filter { participantIds.contains($0.key) }
                            : [:]

                        if await viewModel.createExpense(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            amount: amount,
                            splitType: splitType,
                            participants: participantIds,
                            customSharesByUserId: sharePayload,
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
                            Text("create_expense_button".localized)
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
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .disabled(!isFormValid || viewModel.isLoading)
                .opacity(isFormValid ? 1 : 0.55)
            }
            .navigationTitle("new_expense".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        handleDismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .appToolbarGlassIconStyle()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("cancel".localized)
                }
            }
            .task {
                await loadMembersIfNeeded()
                ensureValidCurrency()
                guard autoFocusTitleField else { return }
                focusedField = .title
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
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
    }

    private func participantName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "you".localized
        }
        if let member = selectableMembers.first(where: { $0.userId == userId }) {
            return memberName(member)
        }
        return String(format: "user_format".localized, "\(userId)")
    }

    private func memberName(_ member: GroupMember) -> String {
        if let resolved = member.resolvedFullName {
            return resolved
        }
        return String(format: "user_format".localized, "\(member.userId)")
    }

    private func loadMembersIfNeeded() async {
        guard members.isEmpty else { return }
        guard loadedMembers.isEmpty else { return }

        isLoadingMembers = true
        membersLoadError = nil
        defer { isLoadingMembers = false }

        do {
            loadedMembers = try await viewModel.fetchGroupMembers()
        } catch {
            membersLoadError = "error_load_members".localized
        }
    }

    private func handleDismiss() {
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func expenseField(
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

private struct DraftMemberToggleRow: View {
    let initials: String
    let name: String
    let subtitle: String
    let isSelected: Bool
    let isLocked: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 36, height: 36)
                .overlay(
                    Text(initials)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.primary)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
            } else {
                ZStack {
                    Circle()
                        .stroke(palette.border, lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: 22, height: 22)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AppColors.background)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            isLocked ? palette.surfaceAlt.opacity(0.5) : Color.clear
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}

private func initials(from name: String) -> String {
    let words = name.split(separator: " ")
    if let first = words.first?.first {
        if words.count > 1, let second = words.last?.first {
            return "\(first)\(second)".uppercased()
        }
        return String(first).uppercased()
    }
    return "?"
}
