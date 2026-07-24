import SwiftUI

struct ContactsView: View {
    enum SheetField: Hashable {
        case invitePhone
        case inviteToken
    }

    struct DebugSeed {
        struct StatusBanner: Equatable {
            enum Tone {
                case success
                case failure

                var icon: String {
                    switch self {
                    case .success:
                        return "checkmark.circle.fill"
                    case .failure:
                        return "exclamationmark.triangle.fill"
                    }
                }

                var tint: Color {
                    switch self {
                    case .success:
                        return AppColors.success
                    case .failure:
                        return AppColors.error
                    }
                }
            }

            let text: String
            let tone: Tone
        }

        let showInviteSheet: Bool
        let showAcceptInviteSheet: Bool
        let invitePhone: String
        let inviteToken: String
        let isAcceptingInvite: Bool
        let autoFocusField: SheetField?
        let statusBanner: StatusBanner?

        init(
            showInviteSheet: Bool = false,
            showAcceptInviteSheet: Bool = false,
            invitePhone: String = "",
            inviteToken: String = "",
            isAcceptingInvite: Bool = false,
            autoFocusField: SheetField? = nil,
            statusBanner: StatusBanner? = nil
        ) {
            self.showInviteSheet = showInviteSheet
            self.showAcceptInviteSheet = showAcceptInviteSheet
            self.invitePhone = invitePhone
            self.inviteToken = inviteToken
            self.isAcceptingInvite = isAcceptingInvite
            self.autoFocusField = autoFocusField
            self.statusBanner = statusBanner
        }
    }

    @StateObject private var viewModel: ContactsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showInviteSheet = false
    @State private var showAcceptInviteSheet = false
    @State private var invitePhone = ""
    @State private var inviteToken = ""
    @State private var acceptInviteError: String?
    @State private var isAcceptingInvite = false
    @State private var isInvitingContact = false
    // Load/sync failures render inside the Friends card in place of the empty
    // state; kept separate from viewModel.errorMessage so invite failures
    // (surfaced inside their sheet) never leak into the Friends card.
    @State private var loadErrorMessage: String?
    @State private var statusBanner: DebugSeed.StatusBanner?
    @State private var showPairChat = false
    @State private var selectedPairId: Int?
    @State private var showGroupChat = false
    @State private var selectedGroupId: Int?
    @State private var showContactAccessPicker = false
    private let shouldAutoFetch: Bool
    private let debugAutoFocusField: SheetField?

    @MainActor
    init(shouldAutoFetch: Bool = true, debugSeed: DebugSeed? = nil) {
        self.init(
            viewModel: ContactsViewModel(),
            pairsViewModel: PairsViewModel(),
            shouldAutoFetch: shouldAutoFetch,
            debugSeed: debugSeed
        )
    }

    @MainActor
    init(
        viewModel: ContactsViewModel,
        shouldAutoFetch: Bool = true,
        debugSeed: DebugSeed? = nil
    ) {
        self.init(
            viewModel: viewModel,
            pairsViewModel: PairsViewModel(),
            shouldAutoFetch: shouldAutoFetch,
            debugSeed: debugSeed
        )
    }

    @MainActor
    init(
        viewModel: ContactsViewModel,
        pairsViewModel: PairsViewModel,
        shouldAutoFetch: Bool = true,
        debugSeed: DebugSeed? = nil
    ) {
        _viewModel = StateObject(wrappedValue: viewModel)
        _pairsViewModel = StateObject(wrappedValue: pairsViewModel)
        _showInviteSheet = State(initialValue: debugSeed?.showInviteSheet ?? false)
        _showAcceptInviteSheet = State(initialValue: debugSeed?.showAcceptInviteSheet ?? false)
        _invitePhone = State(initialValue: debugSeed?.invitePhone ?? "")
        _inviteToken = State(initialValue: debugSeed?.inviteToken ?? "")
        _isAcceptingInvite = State(initialValue: debugSeed?.isAcceptingInvite ?? false)
        _statusBanner = State(initialValue: debugSeed?.statusBanner)
        // Debug fixtures seed a load failure through the view model before
        // the view exists; production paths start from a fresh view model.
        _loadErrorMessage = State(initialValue: viewModel.errorMessage)
        self.shouldAutoFetch = shouldAutoFetch
        self.debugAutoFocusField = debugSeed?.autoFocusField
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        List {
            if appState.shouldShowContactsSyncReminder {
                ContactsSyncReminderSection(
                    palette: palette,
                    onSync: triggerSyncContacts,
                    onSnooze: snoozeContactsReminder
                )
            }

            ContactsFriendsSection(
                contacts: viewModel.contacts,
                isLoadingContacts: viewModel.isLoading,
                isCreatingPair: pairsViewModel.isLoading,
                onSync: triggerSyncContacts,
                onSelectContact: { contact in
                    openPairChat(for: contact)
                },
                loadError: loadErrorMessage,
                onRetry: retryLoadContacts
            )

            ContactsInvitesSection(
                onInvite: presentInviteSheet,
                onAcceptInvite: presentAcceptInviteSheet
            )

            // Load failures render inside the Friends card above; the bottom
            // slot is reserved for transient status toasts only.
            if let syncStatusMessage = viewModel.syncStatusMessage, !syncStatusMessage.isEmpty {
                ContactsStatusSection(
                    icon: "checkmark.circle.fill",
                    text: syncStatusMessage,
                    tint: AppColors.success
                )
            }

            if let statusBanner {
                // Failures speak the shared error grammar; success stays a
                // quiet, self-dismissing status line.
                if statusBanner.tone == .failure {
                    Section {
                        AppErrorBanner(message: statusBanner.text)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                } else {
                    ContactsStatusSection(
                        icon: statusBanner.tone.icon,
                        text: statusBanner.text,
                        tint: statusBanner.tone.tint
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("action_contacts".localized)
        .navigationBarTitleDisplayMode(.large)
        .task {
            await fetchContactsIfNeeded()
        }
        // Success confirmations are transient toasts; failures stay until acted on.
        .task(id: statusBanner) {
            guard statusBanner?.tone == .success else { return }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            statusBanner = nil
        }
        .task(id: viewModel.syncStatusMessage) {
            guard let message = viewModel.syncStatusMessage, !message.isEmpty else { return }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            viewModel.syncStatusMessage = nil
        }
        .sheet(isPresented: $showInviteSheet) {
            InviteContactSheetView(
                invitePhone: $invitePhone,
                inviteLink: viewModel.inviteLink,
                errorMessage: viewModel.errorMessage,
                isSubmitting: isInvitingContact,
                autoFocus: debugAutoFocusField == .invitePhone,
                palette: palette,
                colorScheme: colorScheme,
                onClose: { showInviteSheet = false },
                onSubmit: {
                    isInvitingContact = true
                    if await viewModel.inviteContact(phone: invitePhone) {
                        AppHaptics.success()
                    } else {
                        AppHaptics.error()
                    }
                    isInvitingContact = false
                }
            )
        }
        .sheet(isPresented: $showAcceptInviteSheet, onDismiss: { acceptInviteError = nil }) {
            AcceptInviteSheetView(
                inviteToken: $inviteToken,
                isSubmitting: isAcceptingInvite,
                errorMessage: acceptInviteError,
                autoFocus: debugAutoFocusField == .inviteToken,
                palette: palette,
                colorScheme: colorScheme,
                onClose: { showAcceptInviteSheet = false },
                onSubmit: {
                    await acceptInvite()
                }
            )
        }
        .navigationDestination(isPresented: $showPairChat) {
            if let pairId = selectedPairId {
                PairChatView(pairId: pairId)
            } else {
                EmptyView()
            }
        }
        .navigationDestination(isPresented: $showGroupChat) {
            if let groupId = selectedGroupId {
                GroupDetailChatView(groupId: groupId)
            } else {
                EmptyView()
            }
        }
        .limitedContactAccessPicker(isPresented: $showContactAccessPicker) {
            Task { await syncContacts() }
        }
    }

    private func fetchContactsIfNeeded() async {
        guard shouldAutoFetch else { return }
        appState.refreshContactsSyncReminder()
        await viewModel.fetchContacts()
        loadErrorMessage = viewModel.errorMessage
        if !viewModel.contacts.isEmpty {
            appState.setContactsSyncStatus(synced: true)
        }
    }

    private func retryLoadContacts() {
        Task {
            await viewModel.fetchContacts()
            loadErrorMessage = viewModel.errorMessage
            if !viewModel.contacts.isEmpty {
                appState.setContactsSyncStatus(synced: true)
            }
        }
    }

    private func triggerSyncContacts() {
        guard !viewModel.hasLimitedContactAccess else {
            showContactAccessPicker = true
            return
        }
        Task { await syncContacts() }
    }

    private func snoozeContactsReminder() {
        appState.snoozeContactsSyncReminder(days: 7)
    }

    private func presentInviteSheet() {
        showInviteSheet = true
    }

    private func presentAcceptInviteSheet() {
        showAcceptInviteSheet = true
    }

    private func openPairChat(for contact: Contact) {
        Task {
            if let pair = await pairsViewModel.createPair(with: contact.id) {
                selectedPairId = pair.id
                showPairChat = true
            } else if let errorMessage = pairsViewModel.errorMessage, !errorMessage.isEmpty {
                statusBanner = .init(text: errorMessage, tone: .failure)
            }
        }
    }

    private func acceptInvite() async {
        let trimmedToken = inviteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { return }

        isAcceptingInvite = true
        acceptInviteError = nil
        let outcome = await appState.acceptInvite(token: trimmedToken)
        isAcceptingInvite = false

        if outcome.success {
            AppHaptics.success()
            statusBanner = .init(text: "msg_invite_accepted".localized, tone: .success)
            inviteToken = ""
            showAcceptInviteSheet = false
            await viewModel.fetchContacts()
            loadErrorMessage = viewModel.errorMessage

            if let context = outcome.context {
                switch context {
                case .pair(let pairId):
                    selectedPairId = pairId
                    showPairChat = true
                case .group(let groupId):
                    selectedGroupId = groupId
                    showGroupChat = true
                }
            }
        } else {
            // The sheet is still open; a banner behind it is invisible.
            AppHaptics.error()
            acceptInviteError = "msg_invite_failed".localized
        }
    }

    private func syncContacts() async {
        let success = await viewModel.syncDeviceContacts()
        loadErrorMessage = viewModel.errorMessage
        if success {
            appState.setContactsSyncStatus(synced: true)
            Analytics.track("contacts_synced_from_profile")
        } else {
            Analytics.track("contacts_sync_failed")
        }
    }
}
