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

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    NavigationLink(destination: EditNameView()) {
                        profileHeaderRow
                            .padding(18)
                            .chatCardStyle(cornerRadius: 24)
                    }
                    .buttonStyle(.plain)

                    profileCardSection(title: "section_quick_actions".localized) {
                        VStack(spacing: 0) {
                            NavigationLink(destination: EditNameView()) {
                                ProfileRow(
                                    icon: "person.text.rectangle",
                                    title: "action_edit_name".localized,
                                    subtitle: "subtitle_update_display".localized,
                                    color: AppColors.primary
                                )
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)

                            profileSectionDivider(palette)

                            NavigationLink(destination: ContactsView()) {
                                ProfileRow(
                                    icon: "person.2.fill",
                                    title: "action_contacts".localized,
                                    subtitle: "subtitle_find_friends".localized,
                                    color: AppColors.success
                                )
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)

#if DEBUG
                            profileSectionDivider(palette)

                            NavigationLink(destination: APIToolsView()) {
                                ProfileRow(
                                    icon: "network",
                                    title: "api_tools_title".localized,
                                    subtitle: "subtitle_endpoints_check".localized,
                                    color: AppColors.info
                                )
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
#endif
                        }
                    }

                    profileCardSection(title: "section_appearance".localized) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("theme_title".localized)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("theme_title".localized, selection: $appThemeRaw) {
                                    ForEach(AppTheme.allCases) { theme in
                                        Text(theme.title).tag(theme.rawValue)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.segmented)
                            }

                            profileSectionDivider(palette)

                            VStack(alignment: .leading, spacing: 8) {
                                Text("language_title".localized)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)

                                Picker("language_title".localized, selection: Binding(
                                    get: { LocalizationManager.shared.language },
                                    set: { LocalizationManager.shared.language = $0 }
                                )) {
                                    ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                                        Text(language.displayName).tag(language)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.segmented)
                            }
                        }
                    }

                    profileCardSection(title: "section_payment_currency".localized) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("subtitle_payment_currency_backend".localized)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.textSecondary)

                            Picker("label_default_pay_currency".localized, selection: $preferredPayCurrencyCode) {
                                Text("option_backend_default_currency".localized).tag("DEFAULT")
                                ForEach(currencyOptions, id: \.self) { code in
                                    Text(code).tag(code)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }

                    profileCardSection(title: "section_preferences".localized) {
                        VStack(spacing: 10) {
                            Toggle(isOn: Binding(
                                get: { pushNotificationManager.isPushPreferenceEnabled },
                                set: { pushNotificationManager.setPushPreference($0, userInitiated: true) }
                            )) {
                                ProfileRow(
                                    icon: "bell.fill",
                                    title: "pref_push".localized,
                                    subtitle: "subtitle_push".localized,
                                    color: .red
                                )
                            }
                            .tint(AppColors.primary)

                            profileSectionDivider(palette)

                            Toggle(isOn: $privacyMode) {
                                ProfileRow(
                                    icon: "eye.slash.fill",
                                    title: "pref_privacy".localized,
                                    subtitle: "subtitle_privacy".localized,
                                    color: AppColors.info
                                )
                            }
                            .tint(AppColors.primary)
                        }
                    }

                    profileCardSection(title: "section_security".localized) {
                        Toggle(isOn: $faceID) {
                            ProfileRow(
                                icon: "faceid",
                                title: "pref_face_id".localized,
                                subtitle: "subtitle_face_id".localized,
                                color: AppColors.success
                            )
                        }
                        .tint(AppColors.primary)
                    }

                    profileCardSection(title: "section_actions".localized) {
                        VStack(spacing: 10) {
                            Button {
                                Task { await appState.logout() }
                            } label: {
                                Text("logout".localized)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppColors.error)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppColors.error.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button(role: .destructive) {
                                Task { _ = await appState.deleteAccount() }
                            } label: {
                                Text("delete_account".localized)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppColors.error)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppColors.error.opacity(0.2))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(versionString)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .preferredColorScheme(AppTheme(rawValue: appThemeRaw)?.colorScheme)
        .task {
            currencyViewModel.applyStoredCurrencyCodes(from: supportedCurrencyCodesStorage)
            pushNotificationManager.refreshAuthorizationStatus()
            if preferredPayCurrencyCode != "DEFAULT",
               !currencyViewModel.currencyCodes.contains(preferredPayCurrencyCode) {
                preferredPayCurrencyCode = "DEFAULT"
            }
        }
    }

    private var profileHeaderRow: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppColors.primary.opacity(0.95), AppColors.primary.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)

                Text(initials)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(displayName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(phoneText)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    ProfilePill(icon: "person.fill", title: roleText)
                    ProfilePill(icon: "checkmark.seal.fill", title: statusText)
                }
            }

            Spacer()
        }
    }

    private func profileCardSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(16)
            .chatCardStyle(cornerRadius: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func profileSectionDivider(_ palette: ChatPalette) -> some View {
        Rectangle()
            .fill(palette.border)
            .frame(height: 1)
            .padding(.leading, 44)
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

private struct ProfilePill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))

            Text(title)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(UIColor.tertiarySystemFill))
        .clipShape(Capsule())
    }
}

private struct ProfileRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.18))
                    .frame(width: 32, height: 32)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
