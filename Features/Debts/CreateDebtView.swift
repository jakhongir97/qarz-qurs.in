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
                    VStack(spacing: AppSpacing.xxLarge) {
                        CreateDebtFormSection(
                            draft: $draft,
                            palette: palette,
                            currencyOptions: currencyOptions,
                            totalAmountPreviewText: totalAmountPreviewText,
                            lenderNamesById: lenderNamesById,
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

                        if let error = viewModel.errorMessage, !error.isEmpty {
                            Text(error)
                                .font(.subheadline)
                                .foregroundStyle(AppColors.error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(AppSpacing.medium)
                                .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
                        }
                    }
                    .padding(.horizontal, AppSpacing.large)
                    .padding(.top, AppSpacing.medium)
                    .padding(.bottom, AppSpacing.xxLarge)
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
                            Text("status_creating".localized)
                                .font(.headline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        } else {
                            Text("create_debt_button".localized)
                                .font(.headline.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                }
                .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                .disabled(!isFormValid || viewModel.isLoading)
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
            }
            .navigationTitle("new_debt_title".localized)
            .navigationBarTitleDisplayMode(.inline)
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
                        .disabled(viewModel.isLoading)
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
        .interactiveDismissDisabled(viewModel.isLoading)
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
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
