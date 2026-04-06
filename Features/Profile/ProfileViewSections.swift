import SwiftUI

struct ProfileAccountSection: View {
    let presentation: ProfileAccountPresentation

    var body: some View {
        Section {
            NavigationLink(destination: EditNameView()) {
                ProfileAccountRow(presentation: presentation)
            }
        }
    }
}

struct ProfileAppearanceSection: View {
    let appTheme: AppTheme
    let appThemeBinding: Binding<AppTheme>
    let languageBinding: Binding<LocalizationManager.Language>

    var body: some View {
        Section("section_appearance".localized) {
            LabeledContent("theme_title".localized) {
                Picker("theme_title".localized, selection: appThemeBinding) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            LabeledContent("language_title".localized) {
                Picker("language_title".localized, selection: languageBinding) {
                    ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            Text(appTheme.subtitle)
                .font(.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
    }
}

struct ProfilePaymentCurrencySection: View {
    let currencyOptions: [String]
    let preferredPayCurrencyCode: Binding<String>

    var body: some View {
        Section("section_payment_currency".localized) {
            LabeledContent("label_default_pay_currency".localized) {
                Picker("label_default_pay_currency".localized, selection: preferredPayCurrencyCode) {
                    Text("option_backend_default_currency".localized).tag("DEFAULT")
                    ForEach(currencyOptions, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            Text("subtitle_payment_currency_backend".localized)
                .font(.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
    }
}

struct ProfilePreferencesSection: View {
    let pushPreferenceEnabled: Bool
    let setPushPreference: (Bool) -> Void
    let privacyMode: Binding<Bool>

    var body: some View {
        Section("section_preferences".localized) {
            Toggle(isOn: Binding(
                get: { pushPreferenceEnabled },
                set: setPushPreference
            )) {
                SettingsLabelRow(
                    icon: "bell.badge.fill",
                    title: "pref_push".localized,
                    subtitle: "subtitle_push".localized,
                    iconColor: AppColors.primary
                )
            }
            .tint(AppColors.primary)

            Toggle(isOn: privacyMode) {
                SettingsLabelRow(
                    icon: "eye.slash.fill",
                    title: "pref_privacy".localized,
                    subtitle: "subtitle_privacy".localized,
                    iconColor: AppColors.primary
                )
            }
            .tint(AppColors.primary)
        }
    }
}

struct ProfileSecuritySection: View {
    let faceID: Binding<Bool>

    var body: some View {
        Section("section_security".localized) {
            Toggle(isOn: faceID) {
                SettingsLabelRow(
                    icon: "faceid",
                    title: "pref_face_id".localized,
                    subtitle: "subtitle_face_id".localized,
                    iconColor: AppColors.primary
                )
            }
            .tint(AppColors.primary)
        }
    }
}

#if DEBUG
struct ProfileDebugToolsSection: View {
    var body: some View {
        Section("section_debug_tools".localized) {
            NavigationLink(destination: DebugUIStateCatalogView()) {
                SettingsLabelRow(
                    icon: "rectangle.on.rectangle.square",
                    title: "title_ui_state_catalog".localized,
                    subtitle: "subtitle_ui_state_catalog".localized,
                    iconColor: AppColors.primary
                )
            }

            NavigationLink(destination: APIToolsView()) {
                SettingsLabelRow(
                    icon: "wrench.and.screwdriver.fill",
                    title: "title_api_tools".localized,
                    subtitle: "subtitle_api_tools".localized,
                    iconColor: AppColors.primary
                )
            }
        }
    }
}
#endif

struct ProfileActionsSection: View {
    let logout: () -> Void
    let deleteAccount: () -> Void

    var body: some View {
        Section("section_actions".localized) {
            Button(role: .destructive, action: logout) {
                Text("logout".localized)
            }

            Button(role: .destructive, action: deleteAccount) {
                Text("delete_account".localized)
            }
        }
    }
}

struct ProfileVersionSection: View {
    let versionString: String

    var body: some View {
        Section {
            Text(versionString)
                .font(.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

private struct ProfileAccountRow: View {
    let presentation: ProfileAccountPresentation

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(AppColors.primary)
                .frame(width: 56, height: 56)
                .overlay {
                    Text(presentation.initials)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppColors.background)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(presentation.displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(presentation.phoneText)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)

                Text("\(presentation.roleText) • \(presentation.statusText)")
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
    }
}

private struct SettingsLabelRow: View {
    let icon: String
    let title: String
    let subtitle: String?
    let iconColor: Color

    var body: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(iconColor)
                    .frame(width: 28, height: 28)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColors.background)
            }

            VStack(alignment: .leading, spacing: subtitle == nil ? 0 : 2) {
                Text(title)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.primary)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                }
            }
        }
    }
}
