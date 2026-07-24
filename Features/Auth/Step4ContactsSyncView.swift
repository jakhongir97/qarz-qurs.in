import SwiftUI

struct Step4ContactsSyncView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @StateObject private var contactsViewModel: ContactsViewModel
    @State private var loadedExistingContacts = false
    @State private var didSyncContacts = false
    @State private var isSyncingDeviceContacts = false
    @State private var showContactAccessPicker = false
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
        AuthScaffold(step: 6, totalSteps: 6, showBackButton: true, onBack: goBack) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.2.fill", metrics: metrics)

                AuthTitleBlock(
                    title: "sync_contacts".localized,
                    subtitle: "find_friends_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("contact_sync_info".localized)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(OnboardingColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !contactsViewModel.contacts.isEmpty {
                            Text(String(format: "synced_contacts_count".localized, contactsViewModel.contacts.count))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                        }

                        if let message = contactsViewModel.syncStatusMessage {
                            Text(message)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Rectangle()
                            .fill(AppColors.tertiaryBackground)
                            .frame(height: 1)

                        Text("synced_contacts".localized)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(OnboardingColors.textPrimary)

                        if contactsViewModel.contacts.isEmpty && !contactsViewModel.isLoading {
                            Text("no_synced_contacts".localized)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                        } else {
                            ForEach(Array(contactsViewModel.contacts.enumerated()), id: \.element.id) { index, contact in
                                AuthSyncedContactLine(contact: contact)

                                if index < contactsViewModel.contacts.count - 1 {
                                    Rectangle()
                                        .fill(AppColors.tertiaryBackground)
                                        .frame(height: 1)
                                }
                            }
                        }

                        if contactsViewModel.isLoading {
                            HStack(spacing: AppSpacing.small) {
                                ProgressView()
                                    .tint(OnboardingColors.textPrimary)

                                Text("syncing".localized)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(OnboardingColors.textSecondary)
                            }
                        }
                    }
                }

                AuthErrorText(contactsViewModel.errorMessage)
                AuthErrorText(viewModel.errorMessage)
            }
            .task { await loadContactsIfNeeded() }
        } bottom: { metrics in
            VStack(spacing: AppSpacing.small) {
                AuthPrimaryButton(
                    title: hasSyncedContacts
                        ? (viewModel.isLoading ? "auth_continuing".localized : "continue".localized)
                        : (isSyncingDeviceContacts || contactsViewModel.isLoading ? "syncing".localized : "contacts_sync_button".localized),
                    isLoading: hasSyncedContacts ? viewModel.isLoading : (isSyncingDeviceContacts || contactsViewModel.isLoading),
                    isEnabled: hasSyncedContacts
                        ? (!isSyncingDeviceContacts && !contactsViewModel.isLoading)
                        : !viewModel.isLoading,
                    metrics: metrics,
                    action: hasSyncedContacts ? completeAuth : syncContacts
                )

                AuthSecondaryButton(
                    title: hasSyncedContacts
                        ? (isSyncingDeviceContacts ? "syncing".localized : "contacts_sync_button".localized)
                        : "skip_for_now".localized,
                    metrics: metrics,
                    action: hasSyncedContacts ? syncContacts : completeAuth
                )
                .disabled(isBusy)
                .opacity(isBusy ? 0.55 : 1)
            }
        }
        .limitedContactAccessPicker(isPresented: $showContactAccessPicker) {
            performContactSync()
        }
    }

    private var hasSyncedContacts: Bool {
        didSyncContacts || !contactsViewModel.contacts.isEmpty
    }

    private var isBusy: Bool {
        isSyncingDeviceContacts || contactsViewModel.isLoading || viewModel.isLoading
    }

    private func loadContactsIfNeeded() async {
        guard shouldLoadExistingContacts, !loadedExistingContacts else { return }
        loadedExistingContacts = true
        await contactsViewModel.fetchContacts()
        didSyncContacts = !contactsViewModel.contacts.isEmpty
    }

    private func syncContacts() {
        guard !isBusy else { return }
        guard !contactsViewModel.hasLimitedContactAccess else {
            showContactAccessPicker = true
            return
        }
        performContactSync()
    }

    private func performContactSync() {
        guard !isBusy else { return }
        isSyncingDeviceContacts = true
        Task {
            defer { isSyncingDeviceContacts = false }
            let success = await contactsViewModel.syncDeviceContacts()
            if success {
                didSyncContacts = true
                Analytics.track("auth_contacts_synced")
            }
        }
    }

    private func completeAuth() {
        guard !isBusy else { return }
        Task { await viewModel.completeAuth(appState: appState, didSyncContacts: didSyncContacts) }
    }

    private func goBack() {
        guard !isBusy else { return }
        appState.markOnboardingStep(5)
        viewModel.goBack()
    }
}

private struct AuthSyncedContactLine: View {
    let contact: Contact

    private var displayName: String {
        let name = [contact.firstName, contact.lastName].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "contact_default_name".localized : name
    }

    private var initials: String {
        let words = displayName.split(separator: " ")
        guard let first = words.first?.first else { return "?" }
        guard words.count > 1, let last = words.last?.first else {
            return String(first).uppercased()
        }
        return "\(first)\(last)".uppercased()
    }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Text(initials)
                .font(.system(.footnote, design: .rounded, weight: .bold))
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 42, height: 42)
                .background(AppColors.primary)
                .clipShape(Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .lineLimit(2)

                Text(contact.formattedPhone)
                    .font(.footnote.weight(.medium).monospacedDigit())
                    .foregroundStyle(OnboardingColors.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: AppSpacing.small)

            Image(systemName: "checkmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(OnboardingColors.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }
}
