import SwiftUI
import UIKit
import UserNotifications

struct Step4ContactsSyncView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @StateObject private var contactsViewModel: ContactsViewModel
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @Environment(\.openURL) private var openURL
    @State private var loadedExistingContacts = false
    @State private var didSyncContacts = false
    @State private var isSyncingDeviceContacts = false
    @State private var showsSyncSuccess = false
    @State private var showsNotificationRationale = false
    @State private var hasAnsweredNotificationRationale = false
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
                // Completion needs its own moment: without it the screen simply
                // reverts to something the user has already seen.
                AuthHeroBadge(
                    icon: showsSyncSuccess ? "checkmark" : "person.2.fill",
                    metrics: metrics,
                    bounceTrigger: showsSyncSuccess
                )

                AuthTitleBlock(
                    title: showsSyncSuccess
                        ? "contacts_synced_title".localized
                        : "sync_contacts".localized,
                    // The default subtitle offers a skip that no longer exists
                    // once matches are on screen.
                    subtitle: hasSyncedContacts
                        ? "find_friends_matched_message".localized
                        : "find_friends_message".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("contact_sync_info".localized)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(OnboardingColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        // Before a sync there is nothing to report, so the card
                        // stays a single privacy line instead of stacking two
                        // "nothing yet" paragraphs under an empty header.
                        if isSyncingContacts {
                            HStack(spacing: AppSpacing.small) {
                                ProgressView()
                                    .tint(OnboardingColors.textPrimary)

                                Text("syncing".localized)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(OnboardingColors.textSecondary)
                            }
                        } else if !contactsViewModel.contacts.isEmpty {
                            AppRowSeparator(leadingInset: 0)

                            AppSectionHeader(
                                title: "synced_contacts".localized,
                                count: contactsViewModel.contacts.count,
                                style: .eyebrow
                            )

                            ForEach(Array(contactsViewModel.contacts.enumerated()), id: \.element.id) { index, contact in
                                AuthSyncedContactLine(contact: contact)

                                if index < contactsViewModel.contacts.count - 1 {
                                    AppRowSeparator(leadingInset: AppIconSize.medium + AppSpacing.medium)
                                }
                            }

                            // A sync that only covered part of the phonebook still
                            // produces matches, so the list on its own reads as a
                            // complete result. The caveat has to travel with it —
                            // the status line below is only reached when nothing
                            // matched at all.
                            if let syncStatus = contactsViewModel.syncStatus, !syncStatus.isComplete {
                                AppRowSeparator(leadingInset: 0)

                                Text(syncStatus.message)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(AppColors.warning)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else if let message = contactsViewModel.syncStatusMessage {
                            AppRowSeparator(leadingInset: 0)

                            Text(message)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(OnboardingColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if let contactsError = contactsViewModel.errorMessage, !contactsError.isEmpty {
                    AuthContactsErrorNotice(
                        message: contactsError,
                        // Never two Open Settings controls at once: the primary
                        // CTA takes the job whenever it is free to.
                        showsOpenSettings: shouldOpenContactsSettings && !primaryOpensSettings,
                        onOpenSettings: openSystemSettings
                    )
                }

                AuthErrorText(viewModel.errorMessage)
            }
            .task { await loadContactsIfNeeded() }
            .task { pushNotificationManager.refreshAuthorizationStatus() }
        } bottom: { metrics in
            VStack(spacing: AppSpacing.small) {
                AuthPrimaryButton(
                    title: primaryButtonTitle,
                    // One spinner per process: the card carries sync progress,
                    // the pill only carries the finish-sign-in call.
                    isLoading: hasSyncedContacts ? viewModel.isLoading : false,
                    isEnabled: isPrimaryButtonEnabled,
                    metrics: metrics,
                    action: primaryButtonAction
                )

                if hasSyncedContacts {
                    AuthSecondaryButton(
                        title: isSyncingContacts ? "syncing".localized : "contacts_resync_button".localized,
                        metrics: metrics,
                        action: syncContacts
                    )
                    .disabled(isBusy)
                    .opacity(isBusy ? 0.55 : 1)
                } else {
                    // Skipping contacts is a co-equal choice, not a throwaway:
                    // before any sync it gets the same height/shape as Sync (an
                    // outlined twin of the filled pill) instead of a diminished
                    // text link that nudges the user into sharing.
                    skipContactsButton(metrics)
                        .disabled(isBusy)
                        .opacity(isBusy ? 0.55 : 1)
                }
            }
        }
        .sheet(isPresented: $showsNotificationRationale) {
            AuthNotificationRationaleSheet(
                onEnable: { answerNotificationRationale(enabled: true) },
                onDecline: { answerNotificationRationale(enabled: false) }
            )
        }
    }

    private var hasSyncedContacts: Bool {
        didSyncContacts || !contactsViewModel.contacts.isEmpty
    }

    private var isSyncingContacts: Bool {
        isSyncingDeviceContacts || contactsViewModel.isLoading
    }

    private var isBusy: Bool {
        isSyncingContacts || viewModel.isLoading
    }

    /// A denied permission cannot be fixed by tapping Sync again, so the copy
    /// that says "allow it in Settings" needs a control that goes there.
    private var shouldOpenContactsSettings: Bool {
        contactsViewModel.shouldOfferContactSettings
    }

    private var primaryOpensSettings: Bool {
        shouldOpenContactsSettings && !hasSyncedContacts
    }

    private var primaryButtonTitle: String {
        if primaryOpensSettings {
            return "action_open_settings".localized
        }
        if hasSyncedContacts {
            return viewModel.isLoading ? "auth_continuing".localized : "continue".localized
        }
        return isSyncingContacts ? "syncing".localized : "contacts_sync_button".localized
    }

    private var isPrimaryButtonEnabled: Bool {
        if primaryOpensSettings { return true }
        if hasSyncedContacts { return !isSyncingContacts }
        return !viewModel.isLoading && !isSyncingContacts
    }

    private func primaryButtonAction() {
        if primaryOpensSettings {
            openSystemSettings()
        } else if hasSyncedContacts {
            completeAuth()
        } else {
            syncContacts()
        }
    }

    private func skipContactsButton(_ metrics: AuthMetrics) -> some View {
        Button(action: completeAuth) {
            Text("skip_for_now".localized)
                .font(.headline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppSpacing.medium)
                .padding(.vertical, AppSpacing.medium)
                .frame(minHeight: metrics.buttonHeight)
                .foregroundStyle(AppColors.primary)
                .background(
                    RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous)
                        .stroke(AppColors.primary.opacity(0.45), lineWidth: 1.5)
                )
                .contentShape(RoundedRectangle(cornerRadius: metrics.buttonRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        contactsViewModel.clearContactSyncRecovery()
        openURL(url)
    }

    private func loadContactsIfNeeded() async {
        guard shouldLoadExistingContacts, !loadedExistingContacts else { return }
        loadedExistingContacts = true
        await contactsViewModel.fetchContacts()
        didSyncContacts = !contactsViewModel.contacts.isEmpty
    }

    private func syncContacts() {
        guard !isBusy else { return }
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
                AppHaptics.success()
                announceSyncSuccess()
                Analytics.track("auth_contacts_synced")
            }
        }
    }

    private func announceSyncSuccess() {
        Task { @MainActor in
            withAnimation(AppMotion.standard) { showsSyncSuccess = true }
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            withAnimation(AppMotion.standard) { showsSyncSuccess = false }
        }
    }

    /// The one moment the OS alert can be preceded by a reason. Signing in is what
    /// activates push, so the ask has to happen before `completeAuth`, not after —
    /// and only while the system has no answer on file yet.
    private var shouldAskAboutNotifications: Bool {
        !hasAnsweredNotificationRationale
            && pushNotificationManager.authorizationStatus == .notDetermined
    }

    private func completeAuth() {
        guard !isBusy else { return }
        guard !shouldAskAboutNotifications else {
            showsNotificationRationale = true
            return
        }
        Task { await viewModel.completeAuth(appState: appState, didSyncContacts: didSyncContacts) }
    }

    /// "Not now" is a real answer, not a deferral: the stored preference goes off,
    /// so signing in raises no system alert at all and Profile > Notifications is
    /// where it can be turned on later. "Turn on" routes through the same
    /// user-initiated path the Profile switch uses, which is what shows the alert.
    ///
    /// Routed through `recordPushRationaleAnswer`, not `setPushPreference`, so this
    /// surface and the root primer share ONE persisted flag. They did not: this
    /// sheet set only the preference, so a "Not now" here left
    /// `hasAnsweredPushRationale` false while the preference went off — and
    /// `needsPushPermissionRationale` requires the preference to be ON, so the root
    /// primer was suppressed for ever, silently. iOS asks once per install; losing
    /// the only remaining ask costs push for the life of the install.
    private func answerNotificationRationale(enabled: Bool) {
        hasAnsweredNotificationRationale = true
        showsNotificationRationale = false
        pushNotificationManager.recordPushRationaleAnswer(enabled: enabled)
        Analytics.track(
            "auth_push_rationale_answered",
            properties: ["enabled": enabled ? "true" : "false"]
        )
        completeAuth()
    }

    private func goBack() {
        guard !isBusy else { return }
        appState.markOnboardingStep(5)
        viewModel.goBack()
    }
}

/// The reason, before the system asks.
///
/// iOS shows its notification alert exactly once per install and a reflexive
/// "Don't Allow" is only recoverable from Settings — so the app's one out-of-app
/// signal, including "your friend confirmed the cash", used to be lost to a prompt
/// that arrived mid-signup over an unrelated screen with nothing said. This says
/// what the notifications are for and lets the person decline here, where declining
/// costs nothing and can be undone in Profile.
private struct AuthNotificationRationaleSheet: View {
    let onEnable: () -> Void
    let onDecline: () -> Void

    // Only promises the app can keep: no due-date reminder exists anywhere in
    // the product yet, so that bullet is gone until the backend reminder job
    // ships — and returns in the same commit that turns it on.
    private static let points = [
        "auth_push_rationale_point_confirmations",
        "auth_push_rationale_point_requests",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Image(systemName: "bell.badge.fill")
                    .font(.title)
                    .foregroundStyle(AppColors.primary)
                    .accessibilityHidden(true)

                Text("auth_push_rationale_title".localized)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("auth_push_rationale_subtitle".localized)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                ForEach(Self.points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppColors.primary)
                            .accessibilityHidden(true)

                        Text(point.localized)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                }
            }

            Spacer(minLength: 0)

            VStack(spacing: AppSpacing.small) {
                Button("auth_push_rationale_enable".localized, action: onEnable)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.appPrimary())

                Button("auth_push_rationale_decline".localized, action: onDecline)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .padding(AppSpacing.xxLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Neither button may be bypassed by a swipe-down: the answer decides
        // whether the OS is asked at all, and a dismissed sheet has no answer.
        .interactiveDismissDisabled()
        .appSheetChrome(detents: [.medium])
    }
}

/// The onboarding twin of the Contacts tab's load-error row: red on the icon
/// only, a local tinted surface instead of red text on bare near-black, and the
/// same Settings escape hatch when the failure is a denied permission.
private struct AuthContactsErrorNotice: View {
    let message: String
    let showsOpenSettings: Bool
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                // Same error glyph as AppErrorBanner/AuthErrorText.
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.error)
                    .accessibilityHidden(true)

                Text(message)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.footnote.weight(.semibold))

            if showsOpenSettings {
                Button("action_open_settings".localized, action: onOpenSettings)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.medium)
                    .frame(minHeight: 44)
                    .background(AppColors.primary, in: Capsule())
                    .contentShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .fill(AppColors.errorSoft)
        )
    }
}

private struct AuthSyncedContactLine: View {
    let contact: Contact

    // One name rule app-wide. Re-deriving it here ignored `display_name` and let
    // a whitespace-only first name render as a blank row, while every other
    // contact row in the app resolves through `ContactPresentation`.
    private var displayName: String {
        ContactPresentation(contact: contact).displayName
    }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: displayName)

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .lineLimit(2)

                if let formattedPhone = contact.formattedPhone {
                    Text(formattedPhone)
                        .font(.footnote.weight(.medium).monospacedDigit())
                        .foregroundStyle(OnboardingColors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            // The name/phone column is the row's payload, so it wins the width
            // fight: without this the trailing status pill can pin it narrow and
            // wrap a long localized name into a vertical character-stack.
            .layoutPriority(1)

            Spacer(minLength: AppSpacing.small)

            // An unlabelled gray tick could mean verified, selected, or already
            // synced — and offered no way to deselect. Say what it means, as
            // status rather than as a control.
            // The unverified branch mirrors `ContactSettingsRow`: the same person
            // must not read as ready-to-chat here and blocked in Profile, should
            // `GET /contacts` ever start emitting `is_verified`.
            AppStatusPill(
                contact.isVerified
                    ? "contacts_on_app_badge".localized
                    : "contact_identity_unverified".localized,
                systemImage: contact.isVerified
                    ? "checkmark"
                    : "person.crop.circle.badge.exclamationmark",
                tint: contact.isVerified ? AppColors.primary : AppColors.warning
            )
            // The badge label (uz "Ilovada" and friends run long) has no line
            // limit of its own; keep it on one line so a squeezed row truncates
            // it instead of letting it stack vertically and crush the name.
            .lineLimit(1)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .combine)
    }
}
