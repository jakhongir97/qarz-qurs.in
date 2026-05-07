import SwiftUI
import UIKit

struct CreateDebtView: View {
    enum FocusField: Hashable {
        case title
    }

    struct DebugSeed {
        let title: String
        let mode: DebtMode
        let splitType: SplitType
        let currencyCode: String
        let perMemberAmount: String
        let period: String
        let dueDate: String
        let selectedMemberIds: Set<Int>
        let customAmountInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            mode: DebtMode = .repayExact,
            splitType: SplitType = .equal,
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            perMemberAmount: String = "",
            period: String = "",
            dueDate: String = "",
            selectedMemberIds: Set<Int> = [],
            customAmountInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.mode = mode
            self.splitType = splitType
            self.currencyCode = currencyCode
            self.perMemberAmount = perMemberAmount
            self.period = period
            self.dueDate = dueDate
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

    @State private var draft = CreateGroupDebtDraft()
    @State private var showMemberSelection = false
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: FocusField?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var availableLenders: [GroupMember] {
        members.filter { $0.userId != appState.currentUser?.id }
    }

    private var lenderNamesById: [Int: String] {
        CreateDebtSectionSupport.lenderNamesById(from: availableLenders)
    }

    private var totalAmountPreviewText: String? {
        draft.totalAmountPreviewText
    }

    private var isFormValid: Bool {
        draft.isFormValid
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        draft.hasUnsavedChanges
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
            _draft = State(
                initialValue: CreateGroupDebtDraft(
                    title: debugSeed.title,
                    mode: debugSeed.mode,
                    splitType: debugSeed.splitType,
                    currencyCode: debugSeed.currencyCode,
                    perMemberAmount: debugSeed.perMemberAmount,
                    period: debugSeed.period,
                    dueDate: debugSeed.dueDate,
                    selectedMemberIds: debugSeed.selectedMemberIds,
                    customAmountInputs: debugSeed.customAmountInputs
                )
            )
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        CreateDebtHeroSection(palette: palette)

                        CreateDebtFormSection(
                            draft: $draft,
                            palette: palette,
                            currencyOptions: currencyOptions,
                            focusedField: $focusedField
                        ) {
                            showMemberSelection = true
                        }

                        if draft.splitType == .custom, !draft.selectedMemberIds.isEmpty {
                            CreateDebtCustomAmountsSection(
                                selectedMemberIds: Array(draft.selectedMemberIds).sorted(),
                                customAmountInputs: $draft.customAmountInputs,
                                lenderNamesById: lenderNamesById,
                                palette: palette
                            )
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
                              let submission = draft.submission(borrowerId: borrowerId) else {
                            return
                        }

                        if await viewModel.createDebt(
                            title: submission.title,
                            amount: submission.amount,
                            borrowerId: submission.borrowerId,
                            lenderIds: submission.lenderIds,
                            mode: submission.mode,
                            splitType: submission.splitType,
                            customAmountsByLenderId: submission.customAmountsByLenderId,
                            currencyCode: submission.currencyCode,
                            period: submission.period,
                            dueDate: submission.dueDate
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
                    selectedMemberIds: $draft.selectedMemberIds,
                    customAmountInputs: $draft.customAmountInputs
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
        .onChange(of: draft.currencyCode) { newValue in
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

    private func handleDismiss() {
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func ensureValidCurrency() {
        draft.currencyCode = CurrencySelectionSupport.validatedSelection(
            current: draft.currencyCode,
            preferredRaw: preferredPayCurrencyCode,
            supportedRaw: supportedCurrencyCodesStorage
        )
    }
}
