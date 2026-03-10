import SwiftUI

struct ContactsView: View {
    enum SheetField: Hashable {
        case invitePhone
        case inviteToken
    }

    struct DebugSeed {
        struct StatusBanner {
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
    @State private var isAcceptingInvite = false
    @State private var statusBanner: DebugSeed.StatusBanner?
    @State private var showPairChat = false
    @State private var selectedPairId: Int?
    @State private var showGroupChat = false
    @State private var selectedGroupId: Int?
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
        self.shouldAutoFetch = shouldAutoFetch
        self.debugAutoFocusField = debugSeed?.autoFocusField
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        List {
            if appState.shouldShowContactsSyncReminder {
                Section("sync_contacts".localized) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("find_friends_message".localized)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 10) {
                            Button {
                                Task { await syncContacts() }
                            } label: {
                                Text("button_sync_contacts".localized)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(AppColors.background)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(AppColors.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }

                            Button {
                                appState.snoozeContactsSyncReminder(days: 7)
                            } label: {
                                Text("skip_for_now".localized)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(palette.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(palette.border, lineWidth: 1)
                                    )
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("section_friends".localized) {
                Button {
                    Task { await syncContacts() }
                } label: {
                    HStack(spacing: 10) {
                        ContactsSettingsIcon(icon: "arrow.triangle.2.circlepath", color: AppColors.primary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("button_sync_contacts".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text("contacts_sync_desc".localized)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if viewModel.isLoading {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isLoading)

                if viewModel.isLoading && viewModel.contacts.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("loading_contacts".localized)
                            .foregroundStyle(.secondary)
                    }
                } else if viewModel.contacts.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("no_contacts_title".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("no_contacts_desc".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                } else {
                    ForEach(viewModel.contacts) { contact in
                        Button {
                            Task {
                                if let pair = await pairsViewModel.createPair(with: contact.id) {
                                    selectedPairId = pair.id
                                    showPairChat = true
                                }
                            }
                        } label: {
                            ContactSettingsRow(contact: contact, isLoading: pairsViewModel.isLoading)
                        }
                        .disabled(pairsViewModel.isLoading)
                    }
                }
            }

            Section("section_invites".localized) {
                Button {
                    showInviteSheet = true
                } label: {
                    HStack(spacing: 10) {
                        ContactsSettingsIcon(icon: "person.badge.plus", color: AppColors.primary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("action_invite_friend".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text("subtitle_invite_friend".localized)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }

                Button {
                    showAcceptInviteSheet = true
                } label: {
                    HStack(spacing: 10) {
                        ContactsSettingsIcon(icon: "link.badge.plus", color: AppColors.primary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("action_accept_token".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text("subtitle_accept_token".localized)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                Section {
                    ContactsStatusRow(icon: "exclamationmark.triangle.fill", text: errorMessage, tint: AppColors.error)
                }
            }

            if let syncStatusMessage = viewModel.syncStatusMessage, !syncStatusMessage.isEmpty {
                Section {
                    ContactsStatusRow(icon: "checkmark.circle.fill", text: syncStatusMessage, tint: AppColors.success)
                }
            }

            if let statusBanner {
                Section {
                    ContactsStatusRow(icon: statusBanner.tone.icon, text: statusBanner.text, tint: statusBanner.tone.tint)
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
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            guard shouldAutoFetch else { return }
            appState.refreshContactsSyncReminder()
            await viewModel.fetchContacts()
            if !viewModel.contacts.isEmpty {
                appState.setContactsSyncStatus(synced: true)
            }
        }
        .sheet(isPresented: $showInviteSheet) {
            InviteContactSheetView(
                invitePhone: $invitePhone,
                inviteLink: viewModel.inviteLink,
                autoFocus: debugAutoFocusField == .invitePhone,
                palette: palette,
                colorScheme: colorScheme,
                onClose: { showInviteSheet = false },
                onSubmit: {
                    _ = await viewModel.inviteContact(phone: invitePhone)
                }
            )
        }
        .sheet(isPresented: $showAcceptInviteSheet) {
            AcceptInviteSheetView(
                inviteToken: $inviteToken,
                isSubmitting: isAcceptingInvite,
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
    }

    private func acceptInvite() async {
        let trimmedToken = inviteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { return }

        isAcceptingInvite = true
        let outcome = await appState.acceptInvite(token: trimmedToken)
        isAcceptingInvite = false

        if outcome.success {
            statusBanner = .init(text: "msg_invite_accepted".localized, tone: .success)
            inviteToken = ""
            showAcceptInviteSheet = false
            await viewModel.fetchContacts()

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
            statusBanner = .init(text: "msg_invite_failed".localized, tone: .failure)
        }
    }

    private func syncContacts() async {
        let success = await viewModel.syncDeviceContacts()
        if success {
            appState.setContactsSyncStatus(synced: true)
            Analytics.track("contacts_synced_from_profile")
        } else {
            Analytics.track("contacts_sync_failed")
        }
    }
}

private struct InviteContactSheetView: View {
    @Binding var invitePhone: String
    let inviteLink: String?
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isPhoneFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("label_phone_number".localized) {
                    TextField("placeholder_phone".localized, text: $invitePhone)
                        .keyboardType(.phonePad)
                        .focused($isPhoneFocused)
                }

                if let inviteLink {
                    Section("section_invite_link".localized) {
                        ShareLink(item: inviteLink) {
                            Label("button_share_link".localized, systemImage: "square.and.arrow.up")
                        }

                        Text(inviteLink)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_invite_friend".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("button_get_link".localized) {
                        Task { await onSubmit() }
                    }
                    .disabled(invitePhone.isEmpty)
                }
            }
            .dismissKeyboardOnTap()
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isPhoneFocused = true
                }
            }
        }
    }
}

private struct AcceptInviteSheetView: View {
    @Binding var inviteToken: String
    let isSubmitting: Bool
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isTokenFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("section_invite_token".localized) {
                    TextField("placeholder_token".localized, text: $inviteToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTokenFocused)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_accept_invite".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await onSubmit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("button_accept".localized)
                        }
                    }
                    .disabled(inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
            .dismissKeyboardOnTap()
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isTokenFocused = true
                }
            }
        }
    }
}

private struct ContactsStatusRow: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)

            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }
}

private struct ContactSettingsRow: View {
    let contact: Contact
    let isLoading: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 10) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 36, height: 36)
                .overlay(
                    Circle()
                        .stroke(palette.border, lineWidth: 1)
                )
                .overlay {
                    Text(initials)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.body)
                    .foregroundStyle(.primary)

                Text(contact.phone)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isLoading {
                ProgressView()
            } else {
                Image(systemName: "message.fill")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.primary)
            }
        }
    }

    private var displayName: String {
        let name = [contact.firstName, contact.lastName].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "contact_default_name".localized : name
    }

    private var initials: String {
        let words = displayName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}

private struct ContactsSettingsIcon: View {
    let icon: String
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color)
            .frame(width: 28, height: 28)
            .overlay {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppColors.background)
            }
    }
}
