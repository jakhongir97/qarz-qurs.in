import SwiftUI

struct Step4ContactsSyncView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @StateObject private var contactsViewModel: ContactsViewModel
    @State private var loadedExistingContacts = false
    @State private var didSyncContacts = false
    private let shouldLoadExistingContacts: Bool

    init(
        viewModel: AuthViewModel,
        contactsViewModel: ContactsViewModel? = nil,
        shouldLoadExistingContacts: Bool = true,
        didSyncContacts: Bool = false
    ) {
        self.viewModel = viewModel
        _contactsViewModel = StateObject(wrappedValue: contactsViewModel ?? ContactsViewModel())
        self.shouldLoadExistingContacts = shouldLoadExistingContacts
        _didSyncContacts = State(initialValue: didSyncContacts)
    }

    var body: some View {
        AuthScaffold(step: 4, totalSteps: 4, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.2.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "sync_contacts".localized,
                    subtitle: "find_friends_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("contact_sync_info".localized)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(OnboardingColors.textSecondary)

                        if !contactsViewModel.contacts.isEmpty {
                            Text(String(format: "synced_contacts_count".localized, contactsViewModel.contacts.count))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                        }

                        if let message = contactsViewModel.syncStatusMessage {
                            Text(message)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("synced_contacts".localized)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OnboardingColors.textPrimary)

                    if contactsViewModel.contacts.isEmpty && !contactsViewModel.isLoading {
                        Text("no_synced_contacts".localized)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(OnboardingColors.textSecondary)
                    } else {
                        ForEach(contactsViewModel.contacts) { contact in
                            AuthSyncedContactRow(contact: contact)
                        }
                    }
                }

                if contactsViewModel.isLoading {
                    ProgressView()
                        .tint(OnboardingColors.textPrimary)
                }

                AuthErrorText(contactsViewModel.errorMessage)
                AuthErrorText(viewModel.errorMessage)
            }
            .task { await loadContactsIfNeeded() }
        } bottom: { metrics in
            VStack(spacing: metrics.bottomSpacing) {
                AuthSecondaryButton(
                    title: contactsViewModel.isLoading ? "syncing".localized : "contacts_sync_button".localized,
                    metrics: metrics,
                    action: syncContacts
                )
                .disabled(contactsViewModel.isLoading || viewModel.isLoading)

                AuthPrimaryButton(
                    title: "continue".localized,
                    isLoading: viewModel.isLoading,
                    isEnabled: true,
                    metrics: metrics,
                    action: completeAuth
                )
            }
        }
    }

    private func loadContactsIfNeeded() async {
        guard shouldLoadExistingContacts, !loadedExistingContacts else { return }
        loadedExistingContacts = true
        await contactsViewModel.fetchContacts()
        didSyncContacts = !contactsViewModel.contacts.isEmpty
    }

    private func syncContacts() {
        Task {
            let success = await contactsViewModel.syncDeviceContacts()
            if success {
                didSyncContacts = true
                Analytics.track("auth_contacts_synced")
            }
        }
    }

    private func completeAuth() {
        Task { await viewModel.completeAuth(appState: appState, didSyncContacts: didSyncContacts) }
    }
}
