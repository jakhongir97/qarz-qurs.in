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
    let appAppearance: AppAppearance
    let appAppearanceBinding: Binding<AppAppearance>
    let languageBinding: Binding<LocalizationManager.Language>

    var body: some View {
        Section("section_appearance".localized) {
            ThemePreviewPicker(selection: appThemeBinding)

            LabeledContent("appearance_title".localized) {
                Picker("appearance_title".localized, selection: appAppearanceBinding) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Label(appearance.title, systemImage: appearance.iconName).tag(appearance)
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

            Text(appAppearance.subtitle)
                .font(.footnote)
                .foregroundStyle(AppColors.textSecondary)
        }
    }
}

private struct ThemePreviewPicker: View {
    @Binding var selection: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("theme_title".localized)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.textSecondary)

            HStack(spacing: 8) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        selection = theme
                    } label: {
                        ThemePreviewTile(
                            theme: theme,
                            isSelected: selection == theme
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(theme.title)
                    .accessibilityValue(selection == theme ? "selected".localized : "")
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ThemePreviewTile: View {
    let theme: AppTheme
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Array(theme.previewSwatches.enumerated()), id: \.offset) { _, swatch in
                    Circle()
                        .fill(swatch)
                        .frame(width: 13, height: 13)
                        .overlay(
                            Circle()
                                .stroke(AppColors.border, lineWidth: 0.7)
                        )
                }

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : theme.iconName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? AppColors.primary : AppColors.textSecondary)
            }

            Text(theme.title)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? AppColors.primary : .primary)
        }
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .topLeading)
        .padding(10)
        .background(isSelected ? AppColors.primarySoft : AppColors.surfaceHighlight)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? AppColors.primary.opacity(0.42) : AppColors.border, lineWidth: 1)
        )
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
                    iconColor: AppColors.privacyAccent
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
                    iconColor: AppColors.securityAccent
                )
            }
            .tint(AppColors.primary)
        }
    }
}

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
                .fill(AppColors.primarySoft)
                .frame(width: 56, height: 56)
                .overlay(
                    Circle()
                        .stroke(AppColors.primary.opacity(0.28), lineWidth: 1)
                )
                .overlay {
                    Text(presentation.initials)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppColors.primary)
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
                    .fill(iconColor.opacity(0.16))
                    .frame(width: 28, height: 28)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(iconColor)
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
