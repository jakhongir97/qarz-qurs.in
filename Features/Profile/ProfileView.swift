import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var faceID = true
    @StateObject private var currencyViewModel = ProfileCurrencyViewModel()
    @StateObject private var pushNotificationManager = PushNotificationManager.shared

    private var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        if build.isEmpty {
            return String(format: "app_version_format".localized, short, "")
                .replacingOccurrences(of: " ()", with: "")
        }
        return String(format: "app_version_format".localized, short, build)
    }

    private var displayName: String {
        let trimmed = appState.currentUser?.firstName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = appState.currentUser?.fullName ?? ""

        if !trimmed.isEmpty { return trimmed }

        let trimmedFull = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedFull.isEmpty ? "user_default_name".localized : trimmedFull
    }

    private var phoneText: String {
        appState.currentUser?.phone ?? "no_phone".localized
    }

    private var roleText: String {
        appState.currentUser?.role?.capitalized ?? "role_member".localized
    }

    private var statusText: String {
        appState.currentUser?.status?.title ?? "status_active".localized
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

    private var currencyOptions: [String] {
        currencyViewModel.currencyCodes
    }

    private var languageBinding: Binding<LocalizationManager.Language> {
        Binding(
            get: { LocalizationManager.shared.language },
            set: { LocalizationManager.shared.language = $0 }
        )
    }

    private var appTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .system
    }

    private var appThemeBinding: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: appThemeRaw) ?? .system },
            set: { appThemeRaw = $0.rawValue }
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        List {
            Section {
                NavigationLink(destination: EditNameView()) {
                    ProfileAccountRow(
                        initials: initials,
                        displayName: displayName,
                        phoneText: phoneText,
                        roleText: roleText,
                        statusText: statusText
                    )
                }
            }

            Section("section_quick_actions".localized) {
                NavigationLink(destination: EditNameView()) {
                    SettingsLabelRow(
                        icon: "person.crop.circle.fill",
                        title: "action_edit_name".localized,
                        subtitle: "subtitle_update_display".localized,
                        iconColor: AppColors.primary
                    )
                }

                NavigationLink(destination: ContactsView()) {
                    SettingsLabelRow(
                        icon: "person.2.fill",
                        title: "action_contacts".localized,
                        subtitle: "subtitle_find_friends".localized,
                        iconColor: AppColors.primary
                    )
                }

#if DEBUG
                NavigationLink(destination: APIToolsView()) {
                    SettingsLabelRow(
                        icon: "network",
                        title: "api_tools_title".localized,
                        subtitle: "subtitle_endpoints_check".localized,
                        iconColor: AppColors.primary
                    )
                }
#endif
            }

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

            Section("section_payment_currency".localized) {
                LabeledContent("label_default_pay_currency".localized) {
                    Picker("label_default_pay_currency".localized, selection: $preferredPayCurrencyCode) {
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

            Section("section_preferences".localized) {
                Toggle(isOn: Binding(
                    get: { pushNotificationManager.isPushPreferenceEnabled },
                    set: { pushNotificationManager.setPushPreference($0, userInitiated: true) }
                )) {
                    SettingsLabelRow(
                        icon: "bell.badge.fill",
                        title: "pref_push".localized,
                        subtitle: "subtitle_push".localized,
                        iconColor: AppColors.primary
                    )
                }
                .tint(AppColors.primary)

                Toggle(isOn: $privacyMode) {
                    SettingsLabelRow(
                        icon: "eye.slash.fill",
                        title: "pref_privacy".localized,
                        subtitle: "subtitle_privacy".localized,
                        iconColor: AppColors.primary
                    )
                }
                .tint(AppColors.primary)
            }

            Section("section_security".localized) {
                Toggle(isOn: $faceID) {
                    SettingsLabelRow(
                        icon: "faceid",
                        title: "pref_face_id".localized,
                        subtitle: "subtitle_face_id".localized,
                        iconColor: AppColors.primary
                    )
                }
                .tint(AppColors.primary)
            }

            Section("section_actions".localized) {
                Button(role: .destructive) {
                    Task { await appState.logout() }
                } label: {
                    Text("logout".localized)
                }

                Button(role: .destructive) {
                    Task { _ = await appState.deleteAccount() }
                } label: {
                    Text("delete_account".localized)
                }
            }

            Section {
                Text(versionString)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            currencyViewModel.applyStoredCurrencyCodes(from: supportedCurrencyCodesStorage)
            pushNotificationManager.refreshAuthorizationStatus()
            if preferredPayCurrencyCode != "DEFAULT",
               !currencyViewModel.currencyCodes.contains(preferredPayCurrencyCode) {
                preferredPayCurrencyCode = "DEFAULT"
            }
        }
    }
}

@MainActor
private final class ProfileCurrencyViewModel: ObservableObject {
    @Published var currencyCodes: [String] = ["UZS", "USD"]

    func applyStoredCurrencyCodes(from storageValue: String) {
        let parsed = storageValue
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }

        if !parsed.isEmpty {
            currencyCodes = Array(Set(parsed)).sorted()
        }
    }
}

private struct ProfileAccountRow: View {
    let initials: String
    let displayName: String
    let phoneText: String
    let roleText: String
    let statusText: String

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(AppColors.primary)
                .frame(width: 56, height: 56)
                .overlay {
                    Text(initials)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppColors.background)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(phoneText)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)

                Text("\(roleText) • \(statusText)")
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
