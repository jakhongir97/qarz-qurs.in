import SwiftUI

struct ContactsView: View {
    @StateObject private var viewModel = ContactsViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @EnvironmentObject private var appState: AppState
    @State private var showInviteSheet = false
    @State private var showAcceptInviteSheet = false
    @State private var invitePhone = ""
    @State private var inviteToken = ""
    @State private var isAcceptingInvite = false
    @State private var inviteStatusMessage: String?
    @State private var showPairChat = false
    @State private var selectedPairId: Int?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if appState.shouldShowContactsSyncReminder {
                        ContactsSyncReminderCard(
                            onSyncNow: {
                                Task { await syncContacts() }
                            },
                            onLater: {
                                appState.snoozeContactsSyncReminder(days: 7)
                            }
                        )
                        .padding(.horizontal)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("contacts_sync_desc".localized)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal)
                        
                        Button {
                            Task { await syncContacts() }
                        } label: {
                            HStack {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                Text(viewModel.isLoading ? "status_syncing".localized : "button_sync_contacts".localized)
                            }
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: [AppColors.info, AppColors.info],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(viewModel.isLoading)
                        .padding(.horizontal)
                    }
                    
                    if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                        ContactsInfoCard(
                            icon: "exclamationmark.triangle.fill",
                            text: errorMessage,
                            color: AppColors.error
                        )
                        .padding(.horizontal)
                    }

                    // Friends Section
                    VStack(spacing: 12) {
                        ContactsSectionHeader(title: "section_friends".localized, subtitle: "subtitle_start_chat".localized)
                            .padding(.horizontal)

                        if viewModel.isLoading && viewModel.contacts.isEmpty {
                            HStack(spacing: 10) {
                                ProgressView()
                                    .tint(.primary)
                                Text("loading_contacts".localized)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .chatCardStyle(cornerRadius: 20)
                            .padding(.horizontal)
                        } else if viewModel.contacts.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "person.2.slash")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundStyle(palette.textSecondary)
                                Text("no_contacts_title".localized)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(.primary)
                                Text("no_contacts_desc".localized)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(palette.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 24)
                            .chatCardStyle(cornerRadius: 22)
                            .padding(.horizontal)
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(viewModel.contacts) { contact in
                                    Button {
                                        Task {
                                            if let pair = await pairsViewModel.createPair(with: contact.id) {
                                                selectedPairId = pair.id
                                                showPairChat = true
                                            }
                                        }
                                    } label: {
                                        ContactRow(contact: contact)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(pairsViewModel.isLoading)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }

                    // Invites Section
                    VStack(spacing: 12) {
                        ContactsSectionHeader(title: "section_invites".localized, subtitle: "subtitle_invites".localized)
                            .padding(.horizontal)
                        
                        Button {
                            showInviteSheet = true
                        } label: {
                            ContactsActionCard(
                                title: "action_invite_friend".localized,
                                subtitle: "subtitle_invite_friend".localized,
                                icon: "person.badge.plus"
                            ) { }
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)

                        Button {
                            showAcceptInviteSheet = true
                        } label: {
                            ContactsActionCard(
                                title: "action_accept_token".localized,
                                subtitle: "subtitle_accept_token".localized,
                                icon: "link.badge.plus"
                            ) { }
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)
                    }
                    
                    if let inviteStatusMessage, !inviteStatusMessage.isEmpty {
                        ContactsInfoCard(
                            icon: "checkmark.circle.fill",
                            text: inviteStatusMessage,
                            color: AppColors.info
                        )
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical)
            }
        }
        .navigationTitle("action_contacts".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            appState.refreshContactsSyncReminder()
            await viewModel.fetchContacts()
            if !viewModel.contacts.isEmpty {
                appState.setContactsSyncStatus(synced: true)
            }
        }
        .sheet(isPresented: $showInviteSheet) {
            NavigationStack {
                Form {
                    Section("label_phone_number".localized) {
                        TextField("placeholder_phone".localized, text: $invitePhone)
                            .keyboardType(.phonePad)
                    }

                    if let link = viewModel.inviteLink {
                        Section("section_invite_link".localized) {
                            ShareLink(item: link) {
                                Label("button_share_link".localized, systemImage: "square.and.arrow.up")
                            }
                            Text(link).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(ChatBackground())
                .navigationTitle("title_invite_friend".localized)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarColorScheme(colorScheme, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("close".localized) { showInviteSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("button_get_link".localized) {
                            Task {
                                await viewModel.inviteContact(phone: invitePhone)
                            }
                        }
                        .disabled(invitePhone.isEmpty)
                    }
                }
                .dismissKeyboardOnTap()
            }
        }
        .sheet(isPresented: $showAcceptInviteSheet) {
            NavigationStack {
                Form {
                    Section("section_invite_token".localized) {
                        TextField("placeholder_token".localized, text: $inviteToken)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .scrollContentBackground(.hidden)
                .background(ChatBackground())
                .navigationTitle("title_accept_invite".localized)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarColorScheme(colorScheme, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("close".localized) { showAcceptInviteSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            Task { await acceptInvite() }
                        } label: {
                            if isAcceptingInvite {
                                ProgressView()
                            } else {
                                Text("button_accept".localized)
                            }
                        }
                        .disabled(inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAcceptingInvite)
                    }
                }
                .dismissKeyboardOnTap()
            }
        }
        .navigationDestination(isPresented: $showPairChat) {
            destinationPairChatView
        }
    }

    @ViewBuilder
    private var destinationPairChatView: some View {
        if let pairId = selectedPairId {
            PairChatView(pairId: pairId)
        } else {
            EmptyView()
        }
    }

    private func acceptInvite() async {
        let trimmedToken = inviteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { return }

        isAcceptingInvite = true
        let success = await appState.acceptInvite(token: trimmedToken)
        isAcceptingInvite = false

        if success {
            inviteStatusMessage = "msg_invite_accepted".localized
            inviteToken = ""
            showAcceptInviteSheet = false
            await viewModel.fetchContacts()
        } else {
            inviteStatusMessage = "msg_invite_failed".localized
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

private struct ContactsSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ContactsInfoCard: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .chatCardStyle(cornerRadius: 16)
    }
}

private struct ContactsSyncReminderCard: View {
    let onSyncNow: () -> Void
    let onLater: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text("sync_contacts".localized)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)

            Text("find_friends_message".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            HStack(spacing: 10) {
                Button(action: onSyncNow) {
                    HStack(spacing: 6) {
                        Image(systemName: "person.2.fill")
                        Text("button_sync_contacts".localized)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(
                            colors: [AppColors.info, AppColors.info],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onLater) {
                    Text("skip_for_now".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(palette.surfaceAlt)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}

private struct ContactsActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(AppColors.info.opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppColors.info)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }
}

private struct ContactRow: View {
    let contact: Contact
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(contact.phone)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(12)
        .chatCardStyle(cornerRadius: 16)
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
