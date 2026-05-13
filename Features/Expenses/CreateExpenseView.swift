import SwiftUI
import UIKit

struct CreateExpenseView: View {
    enum FocusField: Hashable {
        case title
    }

    struct DebugSeed {
        let title: String
        let amount: String
        let currencyCode: String
        let period: String
        let dueDate: String
        let splitType: SplitType
        let selectedMemberIds: Set<Int>
        let customShareInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            amount: String = "",
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            period: String = "",
            dueDate: String = "",
            splitType: SplitType = .equal,
            selectedMemberIds: Set<Int> = [],
            customShareInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.amount = amount
            self.currencyCode = currencyCode
            self.period = period
            self.dueDate = dueDate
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

    @State private var draft = CreateGroupExpenseDraft()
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

    private var memberNamesById: [Int: String] {
        CreateExpenseSectionSupport.memberNamesById(from: selectableMembers)
    }

    private var participantNamesById: [Int: String] {
        var names = memberNamesById
        if let currentUserId {
            names[currentUserId] = "you".localized
        }
        return names
    }

    private var participantIds: [Int] {
        draft.participantIds(currentUserId: currentUserId)
    }

    private var customShareTotalsMatch: Bool {
        draft.customShareTotalsMatch(currentUserId: currentUserId)
    }

    private var isFormValid: Bool {
        draft.isFormValid(currentUserId: currentUserId)
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        draft.hasUnsavedChanges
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
            _draft = State(
                initialValue: CreateGroupExpenseDraft(
                    title: debugSeed.title,
                    amount: debugSeed.amount,
                    currencyCode: debugSeed.currencyCode,
                    period: debugSeed.period,
                    dueDate: debugSeed.dueDate,
                    splitType: debugSeed.splitType,
                    selectedMemberIds: debugSeed.selectedMemberIds,
                    customShareInputs: debugSeed.customShareInputs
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
                        CreateExpenseHeroSection(palette: palette)

                        CreateExpenseFormSection(
                            draft: $draft,
                            palette: palette,
                            currencyOptions: currencyOptions,
                            focusedField: $focusedField
                        )

                        CreateExpenseParticipantsSection(
                            selectableMembers: selectableMembers,
                            selectedMemberIds: draft.selectedMemberIds,
                            isLoadingMembers: isLoadingMembers,
                            membersLoadError: membersLoadError,
                            memberNamesById: memberNamesById,
                            palette: palette
                        ) { memberId in
                            draft.toggleParticipant(memberId)
                        }

                        if draft.splitType == .custom {
                            CreateExpenseCustomSharesSection(
                                participantIds: participantIds,
                                participantNamesById: participantNamesById,
                                customShareInputs: $draft.customShareInputs,
                                amountText: draft.amount,
                                totalsMatch: customShareTotalsMatch,
                                palette: palette
                            )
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
                        guard let submission = draft.submission(currentUserId: currentUserId) else {
                            return
                        }

                        if await viewModel.createExpense(
                            title: submission.title,
                            amount: submission.amount,
                            splitType: submission.splitType,
                            participants: submission.participants,
                            customSharesByUserId: submission.customSharesByUserId,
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
            .overlay(alignment: .topLeading) {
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
                .padding(.leading, 20)
                .padding(.top, 6)
                .offset(y: -56)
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
        .onChange(of: draft.currencyCode) { newValue in
            preferredPayCurrencyCode = MoneyCodec.normalizedCurrencyCode(newValue) ?? "DEFAULT"
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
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

    private func ensureValidCurrency() {
        draft.currencyCode = CurrencySelectionSupport.validatedSelection(
            current: draft.currencyCode,
            preferredRaw: preferredPayCurrencyCode,
            supportedRaw: supportedCurrencyCodesStorage
        )
    }
}
