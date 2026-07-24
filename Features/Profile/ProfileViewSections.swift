import SwiftUI
import UIKit
import LocalAuthentication

struct ProfileAccountSection: View {
    let presentation: ProfileAccountPresentation

    var body: some View {
        NavigationLink(destination: EditNameView()) {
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
                        .padding(.horizontal, AppSpacing.medium)
                        .padding(.vertical, AppSpacing.small)
                        .background(AppColors.onPrimary, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.xLarge)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Every hero in the app — Home, Balance, Debt, Expense, Bundle — is an
        // xLarge-radius inverse card. The flagship surface must not change
        // shape when the user moves from Home to Profile.
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        .accessibilityElement(children: .combine)
        .accessibilityHint("action_edit_name".localized)
        // Long-press-to-copy on the account hero is a small native courtesy and
        // reuses the phoneText already resolved for the surface. Tapping the
        // hero still pushes the name editor.
        .contextMenu {
            Button {
                UIPasteboard.general.string = presentation.phoneText
                AppHaptics.selection()
            } label: {
                Label("label_phone_number".localized, systemImage: "doc.on.doc")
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
        NavigationLink(destination: ContactsView()) {
            HStack(spacing: AppSpacing.medium) {
                SettingsLabelRow(
                    icon: "person.2.fill",
                    title: "action_contacts".localized,
                    subtitle: "profile_contacts_subtitle".localized
                )

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, AppSpacing.large)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ProfileAppearanceSection: View {
    let appAppearance: AppAppearance
    let appAppearanceBinding: Binding<AppAppearance>
    let languageBinding: Binding<LocalizationManager.Language>

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: AppSpacing.medium) {
                SettingsLabelRow(
                    icon: appAppearance.iconName,
                    title: "appearance_title".localized,
                    subtitle: appAppearance.subtitle
                )

                Spacer(minLength: AppSpacing.small)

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
            .padding(.vertical, AppSpacing.large)

            AppRowSeparator(leadingInset: ProfileRowMetrics.separatorInset)

            HStack(spacing: AppSpacing.medium) {
                SettingsLabelRow(
                    icon: "globe",
                    title: "language_title".localized,
                    subtitle: nil
                )

                Spacer(minLength: AppSpacing.small)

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
            .padding(.vertical, AppSpacing.large)
        }
    }
}

struct ProfilePaymentCurrencySection: View {
    let currencyOptions: [String]
    let preferredPayCurrencyCode: Binding<String>

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            SettingsLabelRow(
                icon: "banknote",
                title: "label_default_pay_currency".localized,
                subtitle: "subtitle_payment_currency_backend".localized
            )

            Spacer(minLength: AppSpacing.small)

            Picker("label_default_pay_currency".localized, selection: preferredPayCurrencyCode) {
                Text("option_backend_default_currency".localized).tag("DEFAULT")
                ForEach(currencyOptions, id: \.self) { code in
                    Text(code).tag(code)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(AppColors.primary)
            .settingsSelectionFeedback(preferredPayCurrencyCode.wrappedValue)
        }
        .padding(.vertical, AppSpacing.large)
    }
}

struct ProfilePreferencesSection: View {
    let pushPreferenceEnabled: Binding<Bool>

    var body: some View {
        Toggle(isOn: pushPreferenceEnabled) {
            SettingsLabelRow(
                icon: "bell.badge.fill",
                title: "pref_push".localized,
                subtitle: "subtitle_push".localized
            )
        }
        .settingsSelectionFeedback(pushPreferenceEnabled.wrappedValue)
        .padding(.vertical, AppSpacing.large)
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
        .padding(.vertical, AppSpacing.large)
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
        // The stored preference defaults to on; if this device can't
        // authenticate (no passcode set), force it off so the next launch
        // doesn't lock the user out of the whole app.
        if !isLockAvailable && faceID.wrappedValue {
            faceID.wrappedValue = false
        }
    }
}

struct ProfileLegalSection: View {
    var body: some View {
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
            .padding(.vertical, AppSpacing.large)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("privacy_policy_link_hint".localized)
    }
}

struct ProfileActionsSection: View {
    let logout: () -> Void
    let deleteAccount: () -> Void
    @State private var isConfirmingAccountDeletion = false
    @State private var isConfirmingLogout = false

    var body: some View {
        VStack(spacing: 0) {
            Button {
                isConfirmingLogout = true
            } label: {
                HStack {
                    Text("logout".localized)
                        .font(.body.weight(.semibold))
                    Spacer()
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(.primary)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Both exit paths ask before acting: an accidental tap can no
            // longer sign the user out (they'd have to re-verify their phone).
            .confirmationDialog(
                "logout".localized,
                isPresented: $isConfirmingLogout,
                titleVisibility: .visible
            ) {
                Button("logout".localized, role: .destructive, action: logout)
                Button("cancel".localized, role: .cancel) { }
            }

            Divider()

            Button {
                isConfirmingAccountDeletion = true
            } label: {
                HStack {
                    Text("delete_account".localized)
                        .font(.body.weight(.semibold))
                    Spacer()
                    Image(systemName: "trash")
                        .font(.body.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(AppColors.error)
                .frame(minHeight: 58)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
}

struct ProfileVersionSection: View {
    let versionString: String

    var body: some View {
        Text(versionString)
            .font(.footnote)
            .foregroundStyle(AppColors.textSecondary)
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
