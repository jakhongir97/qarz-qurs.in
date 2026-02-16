import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue
    @AppStorage("preferred_pay_currency_code") private var preferredPayCurrencyCode = "DEFAULT"
    @AppStorage("supported_currency_codes") private var supportedCurrencyCodesStorage = "UZS,USD"

    @AppStorage("pref_push_notifications") private var pushNotifications = true
    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage("pref_face_id") private var faceID = true
    @StateObject private var currencyViewModel = ProfileCurrencyViewModel()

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
        List {
            Section {
                NavigationLink(destination: EditNameView()) {
                    profileHeaderRow
                }
            }

            Section("section_quick_actions".localized) {
                NavigationLink(destination: EditNameView()) {
                    ProfileRow(
                        icon: "person.text.rectangle",
                        title: "action_edit_name".localized,
                        subtitle: "subtitle_update_display".localized,
                        color: AppColors.info
                    )
                }
                
                NavigationLink(destination: ContactsView()) {
                    ProfileRow(
                        icon: "person.2.fill",
                        title: "action_contacts".localized,
                        subtitle: "subtitle_find_friends".localized,
                        color: AppColors.success
                    )
                }

#if DEBUG
                NavigationLink(destination: APIToolsView()) {
                    ProfileRow(
                        icon: "network",
                        title: "api_tools_title".localized,
                        subtitle: "subtitle_endpoints_check".localized,
                        color: AppColors.info
                    )
                }
#endif
            }
            

            
            Section("section_appearance".localized) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("theme_title".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    
                    Picker("theme_title".localized, selection: $appThemeRaw) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.title)
                                .tag(theme.rawValue)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 12) {
                    Text("language_title".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    
                    Picker("language_title".localized, selection: Binding(
                        get: { LocalizationManager.shared.language },
                        set: { LocalizationManager.shared.language = $0 }
                    )) {
                        ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                            Text(language.displayName)
                                .tag(language)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)
            }

            Section("section_payment_currency".localized) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("subtitle_payment_currency_backend".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)

                    Picker("label_default_pay_currency".localized, selection: $preferredPayCurrencyCode) {
                        Text("option_backend_default_currency".localized).tag("DEFAULT")
                        ForEach(currencyOptions, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)

                    if currencyViewModel.isLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("loading".localized)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    } else if let errorMessage = currencyViewModel.errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.red)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("section_preferences".localized) {
                Toggle(isOn: $pushNotifications) {
                    ProfileRow(
                        icon: "bell.fill",
                        title: "pref_push".localized,
                        subtitle: "subtitle_push".localized,
                        color: .red
                    )
                }
                .tint(AppColors.info)
                
                Toggle(isOn: $privacyMode) {
                    ProfileRow(
                        icon: "eye.slash.fill",
                        title: "pref_privacy".localized,
                        subtitle: "subtitle_privacy".localized,
                        color: AppColors.info
                    )
                }
                .tint(AppColors.info)
            }
            
            Section("section_security".localized) {
                Toggle(isOn: $faceID) {
                    ProfileRow(
                        icon: "faceid",
                        title: "pref_face_id".localized,
                        subtitle: "subtitle_face_id".localized,
                        color: AppColors.success
                    )
                }
                .tint(AppColors.info)
            }
            
            Section {
                Button(action: {
                    Task { await appState.logout() }
                }) {
                    HStack {
                        Spacer()
                        Text("logout".localized)
                            .fontWeight(.semibold)
                            .foregroundStyle(.red)
                        Spacer()
                    }
                }
                
                Button(role: .destructive) {
                    Task {
                        _ = await appState.deleteAccount()
                    }
                } label: {
                    HStack {
                        Spacer()
                        Text("delete_account".localized)
                            .fontWeight(.semibold)
                            .foregroundStyle(.red)
                        Spacer()
                    }
                }
            }

            Text(versionString)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .listRowBackground(Color.clear)
        }
        .listStyle(.insetGrouped)
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .preferredColorScheme(AppTheme(rawValue: appThemeRaw)?.colorScheme)
        .task {
            currencyViewModel.applyStoredCurrencyCodes(from: supportedCurrencyCodesStorage)
            await currencyViewModel.fetchCurrencyCodes()
            supportedCurrencyCodesStorage = currencyViewModel.currencyCodes.joined(separator: ",")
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
                            colors: [Color.accentColor.opacity(0.9), Color.accentColor.opacity(0.5)],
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
        .padding(.vertical, 6)
    }

    private var appearanceRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("theme_title".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Picker("theme_title".localized, selection: $appThemeRaw) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.title)
                        .tag(theme.rawValue)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
        .padding(.vertical, 4)
    }

    private var languageRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("language_title".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            
            Picker("language_title".localized, selection: Binding(
                get: { LocalizationManager.shared.language },
                set: { LocalizationManager.shared.language = $0 }
            )) {
                ForEach(LocalizationManager.Language.allCases, id: \.self) { language in
                    Text(language.displayName)
                        .tag(language)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
        .padding(.vertical, 4)
    }
}

@MainActor
private final class ProfileCurrencyViewModel: ObservableObject {
    @Published var currencyCodes: [String] = ["UZS", "USD"]
    @Published var isLoading = false
    @Published var errorMessage: String?

    func applyStoredCurrencyCodes(from storageValue: String) {
        let parsed = storageValue
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }

        if !parsed.isEmpty {
            currencyCodes = Array(Set(parsed)).sorted()
        }
    }

    func fetchCurrencyCodes() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        do {
            let response: AppEnumsResponse = try await APIClient.shared.request(.enums)
            let fetchedCodes = response.currencyCodes
            if !fetchedCodes.isEmpty {
                currencyCodes = fetchedCodes
            }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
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

private struct ProfileNavigationRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.18))
                    .frame(width: 32, height: 32)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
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
        .padding(.vertical, 4)
    }
}

private struct ProfileToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.18))
                        .frame(width: 32, height: 32)

                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tint)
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
            .padding(.vertical, 4)
        }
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
        .padding(.vertical, 4)
    }
}
