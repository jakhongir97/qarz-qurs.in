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
    // The invite sheet owns its failure the same way the accept sheet does. It
    // used to read `viewModel.errorMessage`, which `fetchContacts()` and
    // `syncDeviceContacts()` also write to, so a list that failed to load
    // greeted the user with a red banner inside a sheet whose action had not
    // been attempted yet.
    @State private var inviteErrorMessage: String?
    @State private var isAcceptingInvite = false
    @State private var isInvitingContact = false
    // Load/sync failures render inside the Friends card in place of the empty
    // state; kept separate from viewModel.errorMessage so invite failures
    // (surfaced inside their sheet) never leak into the Friends card.
    @State private var loadErrorMessage: String?
    // A pair-creation failure is scoped to the row that produced it, so it
    // renders inside the Friends card instead of a page-level banner.
    @State private var pairErrorMessage: String?
    @State private var pairErrorContactId: Int?
    // Only the tapped contact spins while its chat is being opened.
    @State private var creatingPairContactId: Int?
    @State private var statusBanner: DebugSeed.StatusBanner?
    @State private var showPairChat = false
    @State private var selectedPairId: Int?
    @State private var showGroupChat = false
    @State private var selectedGroupId: Int?
    @State private var contactSearchText = ""
    /// Directory search — the only route to a registered person who is not a
    /// matched phonebook contact. Everything else on this screen requires the
    /// device address book to have found them first.
    @State private var showFindPeople = false
    /// Seeds the search with the number an invite was just refused for.
    @State private var findPeopleQuery = ""
    /// Contacts is reachable from two tabs, so the destination of a tapped row
    /// depends on where the screen is standing — see `handOffToChatsTab`.
    @Environment(\.mainTabRouter) private var mainTabRouter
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
        // Success stays a page-level toast; a seeded failure lands in the card
        // whose action it belongs to, exactly like a real one.
        _statusBanner = State(
            initialValue: debugSeed?.statusBanner.flatMap { $0.tone == .success ? $0 : nil }
        )
        _pairErrorMessage = State(
            initialValue: debugSeed?.statusBanner.flatMap { $0.tone == .failure ? $0.text : nil }
        )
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
                    onSync: triggerSyncContacts,
                    onSnooze: snoozeContactsReminder,
                    isSyncDisabled: viewModel.isLoading
                )
            }

            // Both status slots sit directly above the card that carries the Sync
            // row, because that is the control they answer. Appended at the bottom
            // of the List — under the whole Friends roster and the Invites section
            // — a four-second confirmation was off-screen for anyone with more than
            // a screenful of friends, so a sync that worked looked like a sync that
            // did nothing and the user tapped it again.
            //
            // Load failures render inside the Friends card below; these two slots
            // carry transient status only.
            if let syncStatus = viewModel.syncStatus {
                ContactsStatusSection(
                    // A sync that could not carry the whole phonebook is not a
                    // success, so it may not wear the success checkmark — that
                    // pairing is how a truncated sync came to read as a complete one.
                    icon: syncStatus.isComplete ? "checkmark.circle.fill" : "exclamationmark.circle.fill",
                    // Resolved here, not at fetch time, so switching the app
                    // language leaves no English sentence under Russian chrome.
                    text: syncStatus.message,
                    tint: syncStatus.isComplete ? AppColors.success : AppColors.warning
                )
            }

            // Failures render next to the control that produced them; this slot
            // carries success confirmations only.
            if let statusBanner {
                ContactsStatusSection(
                    icon: statusBanner.tone.icon,
                    text: statusBanner.text,
                    tint: statusBanner.tone.tint
                )
            }

            ContactsFriendsSection(
                contacts: viewModel.contacts,
                isLoadingContacts: viewModel.isLoading,
                isSyncing: viewModel.isSyncingContacts,
                creatingPairContactId: creatingPairContactId,
                onSync: triggerSyncContacts,
                onSelectContact: { contact in
                    openPairChat(for: contact)
                },
                loadError: loadErrorMessage,
                onRetry: viewModel.shouldOfferContactSettings
                    ? triggerSyncContacts
                    : retryLoadContacts,
                showsOpenSettings: viewModel.shouldOfferContactSettings,
                onOpenSettings: clearContactSyncRecovery,
                actionError: pairErrorMessage,
                actionErrorContactId: pairErrorContactId,
                onInvite: presentInviteSheet,
                searchText: contactSearchText
            )

            ContactsInvitesSection(
                onInvite: presentInviteSheet,
                onAcceptInvite: presentAcceptInviteSheet,
                onFindPeople: { presentFindPeople(seededWith: "") }
            )
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("action_contacts".localized)
        .navigationBarTitleDisplayMode(.large)
        // The expected native pattern for a people list: the system installs a
        // search field under the large title that collapses on scroll and
        // expands on pull, filtering the roster by name or number.
        .searchable(
            text: $contactSearchText,
            placement: .navigationBarDrawer(displayMode: .automatic)
        )
        .task {
            await fetchContactsIfNeeded()
        }
        // Every other server-backed list in the app answers the pull gesture;
        // this one taught users it does nothing.
        .refreshable {
            await viewModel.fetchContacts()
            loadErrorMessage = viewModel.errorMessage
        }
        // Success confirmations are transient toasts; failures stay until acted on.
        .task(id: statusBanner) {
            guard statusBanner?.tone == .success else { return }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            // A confirmation toast that eases out reads as intentional feedback
            // rather than a layout glitch.
            withAnimation(AppMotion.standard) { statusBanner = nil }
        }
        .task(id: viewModel.syncStatus) {
            // Only confirmations are transient. A partial sync names numbers the
            // app never checked; timing that out would put the user back where
            // the silent truncation left them.
            guard let syncStatus = viewModel.syncStatus, syncStatus.isComplete else { return }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(AppMotion.standard) { viewModel.syncStatus = nil }
        }
        .sheet(isPresented: $showInviteSheet, onDismiss: resetInviteSheetState) {
            InviteContactSheetView(
                invitePhone: $invitePhone,
                inviteLink: viewModel.inviteLink,
                // The shared message names the inviter's number because a
                // device-contacts sync matches on phone numbers; the invite URL
                // the server mints leads nowhere and is never shared.
                inviterPhone: appState.currentUser?.phone,
                errorMessage: inviteErrorMessage,
                // Decided on the machine code, never on the localized sentence:
                // 409 `contact.user_already_registered` is the one refusal that
                // means "they ARE on Qarz-Qurs", and it is the refusal whose copy
                // sends the user to contacts they do not have.
                onFindThisPerson: viewModel.inviteErrorPayload?.code == "contact.user_already_registered"
                    ? { presentFindPeople(seededWith: invitePhone) }
                    : nil,
                isSubmitting: isInvitingContact,
                autoFocus: debugAutoFocusField == .invitePhone,
                palette: palette,
                colorScheme: colorScheme,
                onClose: { showInviteSheet = false },
                onSubmit: {
                    isInvitingContact = true
                    inviteErrorMessage = nil
                    // The previous number's link may not survive into this
                    // attempt: if the call fails, a live Share button sitting
                    // under the error banner would still be offering the first
                    // friend's invitation.
                    viewModel.inviteLink = nil
                    if await viewModel.inviteContact(phone: invitePhone) {
                        AppHaptics.success()
                    } else {
                        AppHaptics.error()
                        // Read after the await: `inviteContact` clears
                        // `errorMessage` before the request, so this is the
                        // sentence this invite produced and nothing older.
                        inviteErrorMessage = viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
                    }
                    isInvitingContact = false
                }
            )
            // A single-field form presents small; .large stays available for
            // the share-invitation block that appears once the invite resolves.
            .appSheetChrome(detents: [.medium, .large])
            // A typed number is never thrown away by an accidental swipe.
            .interactiveDismissDisabled(isInvitingContact || !invitePhone.isEmpty)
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
            // One field plus an optional error banner never needs full height.
            .appSheetChrome(detents: [.medium])
            .interactiveDismissDisabled(
                isAcceptingInvite || !inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            )
        }
        .sheet(isPresented: $showFindPeople) {
            FindPeopleView(initialQuery: findPeopleQuery) { pairId in
                // Reuses this screen's own routing decision rather than pushing a
                // second live copy of a conversation the Chats tab may already own.
                if !handOffToChatsTab(.pair(pairId)) {
                    selectedPairId = pairId
                    showPairChat = true
                }
            }
            .appSheetChrome(detents: [.large])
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
        Task { await syncContacts() }
    }

    private func clearContactSyncRecovery() {
        loadErrorMessage = nil
        viewModel.clearContactSyncRecovery()
    }

    private func snoozeContactsReminder() {
        appState.snoozeContactsSyncReminder(days: 7)
    }

    private func presentInviteSheet() {
        // Nothing from the previous invite may be on screen when the sheet opens
        // again: the leftover number silently disabled swipe-to-dismiss, and the
        // leftover link put a live Share button next to a different friend's
        // number.
        resetInviteSheetState()
        showInviteSheet = true
    }

    private func resetInviteSheetState() {
        invitePhone = ""
        inviteErrorMessage = nil
        viewModel.inviteLink = nil
    }

    private func presentAcceptInviteSheet() {
        showAcceptInviteSheet = true
    }

    /// Opens directory search, optionally on the number the caller was already
    /// looking at. Closing the invite sheet first: two sheets cannot be presented
    /// from the same anchor at once.
    private func presentFindPeople(seededWith phone: String) {
        findPeopleQuery = ContactPhoneNormalization.normalize(phone) ?? phone
        guard showInviteSheet else {
            showFindPeople = true
            return
        }
        showInviteSheet = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            showFindPeople = true
        }
    }

    /// Sends the user to the Chats tab's copy of a conversation instead of pushing
    /// a second one here, and reports whether it took the navigation.
    ///
    /// This screen is reachable from two places. From the Chats tab it is already
    /// standing on that tab's stack, so pushing the chat on top of it is the native
    /// continuation of one journey and nothing is duplicated. From Profile (and from
    /// Home's empty state) it is not: a push there leaves two live instances of the
    /// same conversation with independent scroll position and refresh state, which is
    /// precisely what `MainTab` and `AppState.requestNavigation` exist to prevent.
    @discardableResult
    private func handOffToChatsTab(_ context: ScopeContext) -> Bool {
        guard let mainTabRouter, mainTabRouter.selection != .chat else { return false }
        appState.requestNavigation(to: context)
        return true
    }

    private func openPairChat(for contact: Contact) {
        guard contact.isVerified else {
            AppHaptics.error()
            pairErrorMessage = "contact_identity_unverified_hint".localized
            pairErrorContactId = contact.id
            return
        }

        appState.performAfterIdentityVerification {
            createPairChat(for: contact)
        }
    }

    private func createPairChat(for contact: Contact) {
        Task {
            creatingPairContactId = contact.id
            pairErrorMessage = nil
            pairErrorContactId = nil
            let pair = await pairsViewModel.createPair(with: contact.id)
            creatingPairContactId = nil

            if let pair {
                if !handOffToChatsTab(.pair(pair.id)) {
                    selectedPairId = pair.id
                    showPairChat = true
                }
            } else {
                AppHaptics.error()
                let failure = pairsViewModel.errorMessage.flatMap { $0.isEmpty ? nil : $0 }
                pairErrorMessage = failure ?? ErrorMessageResolver.fallbackMessage
                pairErrorContactId = contact.id
            }
        }
    }

    private func acceptInvite() async {
        let trimmedToken = inviteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { return }

        isAcceptingInvite = true
        acceptInviteError = nil
        let acceptance = await viewModel.acceptInvite(token: trimmedToken)
        isAcceptingInvite = false

        switch acceptance {
        case .accepted(let context):
            AppHaptics.success()
            withAnimation(AppMotion.standard) {
                statusBanner = .init(text: "msg_invite_accepted".localized, tone: .success)
            }
            inviteToken = ""
            showAcceptInviteSheet = false
            await viewModel.fetchContacts()
            loadErrorMessage = viewModel.errorMessage

            if let context, !handOffToChatsTab(context) {
                switch context {
                case .pair(let pairId):
                    selectedPairId = pairId
                    showPairChat = true
                case .group(let groupId):
                    selectedGroupId = groupId
                    showGroupChat = true
                }
            }
        case .notLinkedYet:
            // A 200 that linked nobody — see `ContactInviteAcceptance`. This used to
            // read as success, so the confirmation "Invite accepted successfully."
            // appeared over a Friends list that came back exactly as it was, with no
            // chat to open and nothing to show for the code the user was given. The
            // sheet stays open and says the code led nowhere instead.
            AppHaptics.error()
            // Not "this code is invalid" — no code can resolve, because the accept
            // endpoint is an unimplemented stub server-side. Saying the link is bad
            // sends the user back to their friend for a new one that cannot work
            // either. `error_code_invite_invalid` stays correct on the `.failed`
            // path, where the server really did refuse a specific token.
            acceptInviteError = "invite_codes_not_available_yet".localized
        case .failed(let message):
            // The sheet is still open; a banner behind it is invisible.
            AppHaptics.error()
            acceptInviteError = message
        }
    }

    private func syncContacts() async {
        let success = await viewModel.syncDeviceContacts()
        loadErrorMessage = viewModel.errorMessage
        if success {
            appState.setContactsSyncStatus(synced: true)
            Analytics.track("contacts_synced_from_profile")
        } else if viewModel.errorMessage != nil {
            // `syncDeviceContacts()` also returns false when it bails before the
            // request because a fetch is already in flight. Nothing was attempted
            // and nothing failed — counting that inflated contacts_sync_failed
            // with taps that never reached the server.
            Analytics.track("contacts_sync_failed")
        }
    }
}
