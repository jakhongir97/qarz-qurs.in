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

    var body: some View {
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
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppColors.primary)

                            Button {
                                appState.snoozeContactsSyncReminder(days: 7)
                            } label: {
                                Text("skip_for_now".localized)
                            }
                            .buttonStyle(.bordered)
                            .tint(.secondary)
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
                        ContactsSettingsIcon(icon: "arrow.triangle.2.circlepath", color: AppColors.info)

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
                        ContactsSettingsIcon(icon: "person.badge.plus", color: AppColors.success)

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
                        ContactsSettingsIcon(icon: "link.badge.plus", color: AppColors.info)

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

            if let inviteStatusMessage, !inviteStatusMessage.isEmpty {
                Section {
                    ContactsStatusRow(icon: "checkmark.circle.fill", text: inviteStatusMessage, tint: AppColors.success)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(UIColor.systemGroupedBackground))
        .navigationTitle("action_contacts".localized)
        .navigationBarTitleDisplayMode(.large)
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
                            Text(link)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(Color(UIColor.systemGroupedBackground))
                .navigationTitle("title_invite_friend".localized)
                .navigationBarTitleDisplayMode(.inline)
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
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(Color(UIColor.systemGroupedBackground))
                .navigationTitle("title_accept_invite".localized)
                .navigationBarTitleDisplayMode(.inline)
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

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(UIColor.tertiarySystemFill))
                .frame(width: 36, height: 36)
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
                    .foregroundStyle(.white)
            }
    }
}
