import SwiftUI
import UIKit
import LocalAuthentication
import UserNotifications

struct ProfileAccountSection: View {
    let presentation: ProfileAccountPresentation
    let identityState: IdentityProfileState
    /// The verified identity behind the badge, for the passport-expiry warning.
    var identification: UserIdentificationSnapshot? = nil
    let requestIdentityVerification: () -> Void

    /// Warns before the gate closes, and states it plainly once it has.
    ///
    /// Nil when there is no known expiry — `passport_expires_on` is nullable and
    /// a null must never be read as expired, or every account the provider gave
    /// no date for would be told to re-verify.
    private var passportNotice: String? {
        guard let identification else { return nil }
        if identification.passportHasExpired() {
            return "identity_passport_expired".localized
        }
        guard identification.passportExpiresSoon(),
              let expiry = identification.passportExpiryDate else {
            return nil
        }
        return String(format: "identity_passport_expiring_soon".localized, AppDateFormat.receipt(expiry))
    }
    // Inside a List a NavigationLink row paints the system disclosure chevron on
    // top of the inverse hero, beside the pencil that already says "edit". The
    // push is driven by state so the card keeps exactly one edit affordance.
    //
    // The flag is owned by `ProfileView` and handed down rather than held here.
    // This hero is a row of that screen's `List`, and a `List` builds its rows
    // lazily, so a `.navigationDestination` registered from inside one is
    // invisible to the NavigationStack whenever the row is not on screen — a
    // device run logged "There's a misplaced navigationDestination(isPresented:
    // destination:) modifier presenting EditNameView. It will be ignored in a
    // future release." The destination now sits on the `List` itself in
    // `ProfileView.body`, which the stack can always see. Only the ownership of
    // the Bool moved: the button still flips one flag and pushes EditNameView.
    let isEditingName: Binding<Bool>

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Button {
                isEditingName.wrappedValue = true
            } label: {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    HStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous)
                            .fill(AppColors.onPrimary)
                            .frame(width: 76, height: 76)
                            .overlay {
                                Text(presentation.initials)
                                    .font(.title2.bold())
                                    .foregroundStyle(AppColors.primary)
                            }
                            .accessibilityHidden(true)

                        Spacer(minLength: AppSpacing.large)

                        Image(systemName: "pencil")
                            .font(.body.bold())
                            .foregroundStyle(AppColors.primary)
                            .frame(width: 44, height: 44)
                            .background(AppColors.onPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                            .accessibilityHidden(true)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text(presentation.displayName)
                            .font(.title.bold())
                            .foregroundStyle(AppColors.onPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(presentation.phoneText)
                            .font(.body)
                            .foregroundStyle(AppColors.onPrimary.opacity(0.68))
                    }

                    // The one inverse hero surface carries name and phone; the pill
                    // appears only when the account has something the user needs
                    // to know (elevated role, non-active status).
                    if let metadataText = presentation.metadataText {
                        Text(metadataText)
                            .font(.caption.bold())
                            .foregroundStyle(AppColors.primary)
                            // A "role • status" pill in uz/ru can run long; keep it a
                            // single tidy capsule that shrinks to fit rather than
                            // wrapping into a lumpy multi-line badge.
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, AppSpacing.medium)
                            .padding(.vertical, AppSpacing.small)
                            .background(AppColors.onPrimary, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("action_edit_name".localized)

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.2))

            switch identityState {
            case .verified:
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Label("profile_identity_verified".localized, systemImage: "checkmark.shield.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, AppSpacing.medium)
                        .padding(.vertical, AppSpacing.small)
                        .background(AppColors.onPrimary, in: Capsule())
                        .accessibilityAddTraits(.isStaticText)

                    // The verification is only good while the passport behind it
                    // is. `identity.verified` re-checks the expiry on every
                    // request, so on the day it passes every money screen starts
                    // answering 403 — mid-session, with no warning unless one is
                    // given here first.
                    if let passportNotice {
                        Label(passportNotice, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.onPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }
            case .required:
                Button(action: requestIdentityVerification) {
                    HStack(spacing: AppSpacing.medium) {
                        Label("profile_identity_title".localized, systemImage: "shield")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.onPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: AppSpacing.small)

                        Text("verify".localized)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppColors.primary)
                            .lineLimit(1)
                            .padding(.horizontal, AppSpacing.medium)
                            .padding(.vertical, AppSpacing.small)
                            .background(AppColors.onPrimary, in: Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("auth_verify_with_myid".localized)
                .accessibilityHint("auth_myid_secure_explanation".localized)
            case .checking:
                HStack(spacing: AppSpacing.small) {
                    ProgressView()
                        .tint(AppColors.onPrimary)
                    Text("profile_identity_checking".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                }
                .accessibilityElement(children: .combine)
            case .review:
                Label("profile_identity_review".localized, systemImage: "exclamationmark.shield.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isStaticText)

            // No Verify row. This is the one place the app can tell a suspended
            // user what is actually wrong — every gated screen just 403s — so it
            // says so plainly and points at the only thing that can help.
            case .restricted:
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Label("account_suspended_title".localized, systemImage: "person.crop.circle.badge.exclamationmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("account_suspended_body".localized)
                        .font(.caption)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.xLarge)
        // Every hero in the app — Home, Balance, Debt, Expense, Bundle — is an
        // xLarge-radius inverse card. The flagship surface must not change
        // shape when the user moves from Home to Profile.
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        // Long-press-to-copy on the account hero is a small native courtesy and
        // reuses the phoneText already resolved for the surface. Tapping the
        // account details still pushes the name editor.
        .contextMenu {
            // Only when there is a number to copy — otherwise the action put the
            // literal words "No phone" on the clipboard.
            if presentation.hasPhone {
                Button {
                    UIPasteboard.general.string = presentation.phoneText
                    AppHaptics.selection()
                } label: {
                    Label("label_phone_number".localized, systemImage: "doc.on.doc")
                }
            }
        }
    }
}

/// Friend sync, "Invite a friend" and "Accept invite token" used to live only
/// behind the Chats "+" menu. Profile is where people look for who they know,
/// so the growth loop gets a first-class row here as well. It sits directly
/// under the identity hero — who you are, then who you know — and needs no
/// header of its own for the same reason the hero has none.
struct ProfileContactsSection: View {
    var body: some View {
        // A List NavigationLink row supplies its own disclosure chevron, tap
        // highlight and row height — the hand-rolled chevron/padding are gone.
        NavigationLink(destination: ContactsView()) {
            SettingsLabelRow(
                icon: "person.2.fill",
                title: "action_contacts".localized,
                subtitle: "profile_contacts_subtitle".localized
            )
        }
    }
}

struct ProfileAppearanceRow: View {
    let appAppearance: AppAppearance
    let appAppearanceBinding: Binding<AppAppearance>

    var body: some View {
        SettingsControlRow {
            SettingsLabelRow(
                icon: appAppearance.iconName,
                title: "appearance_title".localized,
                subtitle: appAppearance.subtitle
            )
        } control: {
            Picker("appearance_title".localized, selection: appAppearanceBinding) {
                ForEach(AppAppearance.allCases) { appearance in
                    Label(appearance.title, systemImage: appearance.iconName).tag(appearance)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(AppColors.primary)
            .settingsSelectionFeedback(appAppearance)
        }
    }
}

/// In-app Dynamic Type floor for readers who want the whole app bigger without
/// leaving for the system Accessibility settings. The picker writes the same
/// AppStorage key the root applies through `.appTextScale`; the subtitle spells
/// out the current choice in plain words for elderly users.
struct ProfileTextScaleRow: View {
    let textScale: AppTextScale
    let textScaleBinding: Binding<AppTextScale>

    var body: some View {
        SettingsControlRow {
            SettingsLabelRow(
                icon: "textformat.size",
                title: "text_scale_title".localized,
                subtitle: textScale.subtitle
            )
        } control: {
            Picker("text_scale_title".localized, selection: textScaleBinding) {
                ForEach(AppTextScale.allCases) { scale in
                    Text(scale.title).tag(scale)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(AppColors.primary)
            .settingsSelectionFeedback(textScale)
        }
        .accessibilityHint("text_scale_hint".localized)
    }
}

struct ProfileLanguageRow: View {
    let languageBinding: Binding<LocalizationManager.Language>

    var body: some View {
        SettingsControlRow {
            SettingsLabelRow(
                icon: "globe",
                title: "language_title".localized,
                subtitle: nil
            )
        } control: {
            Picker("language_title".localized, selection: languageBinding) {
                ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(AppColors.primary)
            .settingsSelectionFeedback(languageBinding.wrappedValue)
        }
    }
}

struct ProfilePaymentCurrencySection: View {
    let currencyOptions: [String]
    let preferredPayCurrencyCode: Binding<String>

    var body: some View {
        SettingsControlRow {
            SettingsLabelRow(
                icon: "banknote",
                title: "label_default_pay_currency".localized,
                subtitle: "subtitle_payment_currency_backend".localized
            )
        } control: {
            // The one currency control, same call shape as the pay flow's copy of
            // this very preference. It stays a pull-down while the list is short
            // and becomes a searchable sheet once `/enums` widens it to the
            // backend's 76 codes — the point at which a hand-rolled menu turns
            // into a blind scroll past AED/AFN/AMD. "Default" is a routing tag,
            // not a currency, so it is passed as a leading option and survives
            // that switch.
            CurrencyPickerControl(
                selection: preferredPayCurrencyCode,
                options: currencyOptions,
                title: "label_default_pay_currency".localized,
                leadingOptions: [
                    CurrencyPickerLeadingOption(
                        tag: "DEFAULT",
                        title: "option_backend_default_currency".localized
                    )
                ],
                allowsSegmented: false
            )
            // Kept from the row this replaces: inside a List row a `.menu` Picker
            // renders its own leading label, which would print the title twice
            // next to `SettingsLabelRow`. The modifier travels through the
            // environment to the control's internal Picker and leaves the
            // searchable-sheet trigger untouched.
            .labelsHidden()
            .tint(AppColors.primary)
            .settingsSelectionFeedback(preferredPayCurrencyCode.wrappedValue)
        }
    }
}

struct ProfilePreferencesSection: View {
    let pushPreferenceEnabled: Binding<Bool>
    /// The system's answer, which outranks the stored preference. Without it the
    /// row read "Push Notifications — Important updates" with the switch ON for a
    /// user who had declined the prompt and could not receive a single alert.
    /// `.provisional` and `.ephemeral` are authorized as far as delivery goes —
    /// `enablePushFlow` registers on both — so only `.denied` is treated as off.
    var authorizationStatus: UNAuthorizationStatus = .authorized
    @Environment(\.openURL) private var openURL

    private var isDeniedBySystem: Bool {
        authorizationStatus == .denied
    }

    var body: some View {
        if isDeniedBySystem {
            // Flipping a preference that cannot take effect is not an action, so
            // the row stops pretending to be a switch and becomes the one thing
            // that can actually fix this — the same shape `ProfileSecuritySection`
            // uses when the device cannot offer the app lock.
            Button {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                openURL(url)
            } label: {
                HStack(spacing: AppSpacing.medium) {
                    SettingsLabelRow(
                        icon: "bell.slash.fill",
                        title: "pref_push".localized,
                        subtitle: "subtitle_push_denied".localized
                    )

                    Spacer(minLength: AppSpacing.small)

                    Image(systemName: "arrow.up.right.square")
                        .font(.subheadline.bold())
                        .foregroundStyle(AppColors.textSecondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Toggle(isOn: pushPreferenceEnabled) {
                SettingsLabelRow(
                    icon: "bell.badge.fill",
                    title: "pref_push".localized,
                    subtitle: "subtitle_push".localized
                )
            }
            .settingsSelectionFeedback(pushPreferenceEnabled.wrappedValue)
        }
    }
}

struct ProfileSecuritySection: View {
    let faceID: Binding<Bool>
    /// Overridable in previews/debug; defaults to a live LAContext check.
    var checkLockAvailability: () -> Bool = {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }
    /// The policy is `deviceOwnerAuthentication`, so the row must name whatever
    /// this device actually has. A Touch ID phone offered a "Face ID" switch
    /// reads as a bug and stops people enabling protection at all.
    var resolveBiometryType: () -> LABiometryType = {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType
    }
    @State private var isLockAvailable = true
    @State private var biometryType: LABiometryType = .faceID

    var body: some View {
        Toggle(isOn: gatedFaceID) {
            SettingsLabelRow(
                icon: lockIcon,
                title: lockTitle,
                subtitle: isLockAvailable
                    ? "subtitle_face_id".localized
                    : "subtitle_face_id_unavailable".localized
            )
        }
        .disabled(!isLockAvailable)
        .settingsSelectionFeedback(gatedFaceID.wrappedValue)
        .onAppear(perform: refreshLockAvailability)
    }

    private var lockTitle: String {
        switch biometryType {
        case .faceID: return "pref_face_id".localized
        case .touchID: return "pref_touch_id".localized
        default: return "pref_app_lock".localized
        }
    }

    private var lockIcon: String {
        switch biometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        default: return "lock.fill"
        }
    }

    /// Never commit the lock on a device that cannot evaluate
    /// `.deviceOwnerAuthentication` — the lock screen would dead-end with
    /// Logout as the only escape.
    private var gatedFaceID: Binding<Bool> {
        Binding(
            get: { faceID.wrappedValue && isLockAvailable },
            set: { newValue in
                guard !newValue || isLockAvailable else {
                    AppHaptics.error()
                    return
                }
                faceID.wrappedValue = newValue
            }
        )
    }

    private func refreshLockAvailability() {
        isLockAvailable = checkLockAvailability()
        biometryType = resolveBiometryType()
        // If this device can't authenticate (no passcode set), force the
        // preference off so the next launch doesn't lock the user out of the
        // whole app on a policy it can never satisfy.
        if !isLockAvailable && faceID.wrappedValue {
            faceID.wrappedValue = false
        }
    }
}

struct ProfileLegalSection: View {
    var body: some View {
        // Blocked users leads the section rather than trailing it. Handoff §13.8
        // requires that "Unblock must exist in the UI" and names Profile as its
        // home, and an App Review tester following a 1.2 script looks for it here
        // first — a safety control found after three legal links reads as an
        // afterthought. It shares the Legal & Privacy section because the section
        // list lives in `ProfileView` and a section of its own cannot be added
        // from here; privacy is the closest true heading it has.
        //
        // The glyph is deliberately not `hand.raised.fill`: the privacy-policy
        // row below already wears it, and one section showing the same icon twice
        // makes both rows harder to find.
        NavigationLink(destination: BlockedUsersView()) {
            SettingsLabelRow(
                icon: "person.crop.circle.badge.xmark",
                title: "blocked_users_title".localized,
                subtitle: "blocked_users_subtitle".localized
            )
        }
        .accessibilityIdentifier("profile_blocked_users_row")

        // The terms are accepted behind a full-screen blocking gate and were then
        // unreachable for the rest of the account's life: `requiresLegalAcceptance`
        // is the only thing that ever rendered them, and it is false the moment the
        // user accepts. This row re-fetches the same `/legal/required` payload the
        // onboarding step reads, so what was agreed to can be read again.
        NavigationLink(destination: ProfileLegalDocumentsView()) {
            SettingsLabelRow(
                icon: "doc.text.fill",
                title: "profile_terms_title".localized,
                subtitle: "profile_terms_subtitle".localized
            )
        }

        Link(destination: ProfileLegalSupport.privacyPolicyURL) {
            HStack(spacing: AppSpacing.medium) {
                SettingsLabelRow(
                    icon: "hand.raised.fill",
                    title: "privacy_policy".localized,
                    subtitle: "privacy_policy_subtitle".localized
                )

                Spacer(minLength: AppSpacing.small)

                // A distinct "leaves the app" glyph so the outbound-link
                // affordance never reads as the money-out / open-obligation
                // arrow that pervades the rest of the financial UI.
                Image(systemName: "arrow.up.right.square")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("privacy_policy_link_hint".localized)

        // The instruction "contact support" appears in several terminal states —
        // the §2.5 MyID wall above all — and had no destination anywhere in the
        // product. This is it.
        Link(destination: ProfileLegalSupport.supportURL) {
            HStack(spacing: AppSpacing.medium) {
                SettingsLabelRow(
                    icon: "lifepreserver.fill",
                    title: "profile_support_title".localized,
                    subtitle: "profile_support_subtitle".localized
                )

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "arrow.up.right.square")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Read-only re-reading of the legal documents the account had to accept.
///
/// It asks `GET /legal/required?context=auth` — the same call the onboarding step
/// makes — rather than reading `AppState.requiredLegalDocuments`, which by
/// definition holds only what is still OUTSTANDING and is therefore empty for
/// every user who has already accepted.
struct ProfileLegalDocumentsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var documents: [LegalDocument] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasLoaded = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        List {
            if isLoading && documents.isEmpty {
                ContactsLoadingRow(title: "auth_loading_terms".localized)
            } else if let errorMessage, !errorMessage.isEmpty {
                AppErrorBanner(message: errorMessage, onRetry: { Task { await load(force: true) } })
                    .padding(.vertical, 4)
            } else if documents.isEmpty {
                AppEmptyState(
                    systemImage: "doc.text",
                    title: "profile_terms_title".localized,
                    subtitle: "profile_terms_unavailable".localized
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            } else {
                ForEach(documents) { document in
                    ProfileLegalDocumentCard(document: document)
                        .listRowInsets(EdgeInsets(
                            top: AppSpacing.small,
                            leading: 0,
                            bottom: AppSpacing.small,
                            trailing: 0
                        ))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("profile_terms_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load(force: false)
        }
        .refreshable {
            await load(force: true)
        }
    }

    private func load(force: Bool) async {
        guard force || !hasLoaded else { return }
        hasLoaded = true
        isLoading = true
        errorMessage = nil
        do {
            let response: APIResponse<LegalRequiredPayload> = try await APIClient.shared
                .request(.legalRequired(context: "auth"))
            documents = ProfileLegalSupport.documents(from: response.data)
        } catch {
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
        isLoading = false
    }
}

/// The same anatomy the acceptance gate uses — title, bullet summary, and the full
/// text behind a disclosure — minus everything about accepting it.
private struct ProfileLegalDocumentCard: View {
    let document: LegalDocument
    /// Same reason as `MyIDLegalDocumentSummary`. This card sits one tap from
    /// the language switcher, so it is the likeliest of the four to be looked
    /// at immediately after a change.
    @ObservedObject private var localization = LocalizationManager.shared

    /// The agreement the user already accepted, shown in their language when a
    /// pinned translation matches it — this is the copy they go back to read.
    private var display: LegalDocumentDisplay { document.display() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(display.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = display.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(summary, id: \.self) { item in
                        Text("• \(item)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Text((display.isTranslation
                  ? "auth_legal_translation_notice"
                  : "auth_legal_language_notice").localized)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let body = display.renderableBody {
                DisclosureGroup("legal_full_text".localized) {
                    Text(body)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                }
                .font(.subheadline)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(shadow: .none)
    }
}

/// Logout as its own native List row. The role-less label keeps logout visually
/// calmer than account deletion, but both exit paths confirm before acting — an
/// accidental tap can't sign the user out (they'd have to re-verify their phone).
struct ProfileLogoutRow: View {
    let logout: () async -> Void
    @State private var isConfirmingLogout = false
    @State private var isLoggingOut = false

    var body: some View {
        Button {
            isConfirmingLogout = true
        } label: {
            HStack(spacing: AppSpacing.small) {
                Label("logout".localized, systemImage: "rectangle.portrait.and.arrow.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                // Sign-out unregisters push and posts /logout before the session is
                // torn down, so on a slow network the row sat there looking dead and
                // invited a second tap. Same in-flight shape the lock screen uses.
                if isLoggingOut {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(isLoggingOut)
        .confirmationDialog(
            "logout".localized,
            isPresented: $isConfirmingLogout,
            titleVisibility: .visible
        ) {
            Button("logout".localized, role: .destructive) {
                guard !isLoggingOut else { return }
                isLoggingOut = true
                Task {
                    await logout()
                    isLoggingOut = false
                }
            }
            Button("cancel".localized, role: .cancel) { }
        }
    }
}

/// Account deletion as a framework-red destructive List row.
struct ProfileDeleteAccountRow: View {
    let deleteAccount: () -> Void
    @State private var isConfirmingAccountDeletion = false

    var body: some View {
        Button(role: .destructive) {
            isConfirmingAccountDeletion = true
        } label: {
            Label("delete_account".localized, systemImage: "trash")
                .font(.body.weight(.semibold))
        }
        .confirmationDialog(
            "delete_account_confirm_title".localized,
            isPresented: $isConfirmingAccountDeletion,
            titleVisibility: .visible
        ) {
            Button("delete_account".localized, role: .destructive, action: deleteAccount)
            Button("cancel".localized, role: .cancel) { }
        } message: {
            Text("delete_account_confirm_message".localized)
        }
    }
}

struct ProfileVersionSection: View {
    let versionString: String

    var body: some View {
        Text(versionString)
            .font(.footnote)
            .foregroundStyle(AppColors.textSecondary)
            // A support conversation starts with an accurate build number, so the
            // one place the app prints it has to be copyable.
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, AppSpacing.small)
    }
}

/// Every settings row shares one glyph column, so their separators share one
/// inset instead of a per-file literal.
enum ProfileRowMetrics {
    static let glyphSize: CGFloat = 42

    static let separatorInset = AppRowSeparator.textColumnInset(
        rowPadding: 0,
        glyphSize: ProfileRowMetrics.glyphSize,
        gap: AppSpacing.medium
    )
}

/// A settings row's label column beside its trailing control — stacked instead of
/// side by side once the reader is at an accessibility text size.
///
/// The picker rows hide the `Picker`'s own label and supply this hand-built label
/// column, which is exactly the arrangement SwiftUI's `Form` would otherwise
/// reflow for them. Losing that adaptation lands hardest on the people the app's
/// own "Largest text, easiest to read" setting exists for: it raises the floor to
/// `.accessibility1`, and at that size a two-line ru label ("Оформление") and its
/// value ("Как в настройках устройства") fight over one line.
private struct SettingsControlRow<Label: View, Control: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let label: Label
    private let control: Control

    init(
        @ViewBuilder label: () -> Label,
        @ViewBuilder control: () -> Control
    ) {
        self.label = label()
        self.control = control()
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                label
                control
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            HStack(spacing: AppSpacing.medium) {
                label

                Spacer(minLength: AppSpacing.small)

                control
            }
        }
    }
}

private struct SettingsLabelRow: View {
    let icon: String
    let title: String
    let subtitle: String?

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.primary)
                // Appearance and app-lock glyphs change name with state (sun ↔
                // moon, faceid ↔ touchid); morph rather than hard-swap them.
                .settingsGlyphTransition(icon)
                .frame(width: ProfileRowMetrics.glyphSize, height: ProfileRowMetrics.glyphSize)
                .background(AppColors.secondaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: subtitle == nil ? 0 : 3) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private extension View {
    /// Selection haptic for the settings pickers/toggles: the native
    /// `.sensoryFeedback` engine on iOS 17+, degrading to a no-op below (the
    /// screen is otherwise unchanged there).
    @ViewBuilder
    func settingsSelectionFeedback<V: Equatable>(_ value: V) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self
        }
    }

    /// Morph a state-driven SF Symbol when its name changes rather than swapping
    /// it out flat. iOS 16 keeps the plain swap.
    @ViewBuilder
    func settingsGlyphTransition(_ name: String) -> some View {
        if #available(iOS 17, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }
}
