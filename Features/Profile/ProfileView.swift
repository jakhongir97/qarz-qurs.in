import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @AppStorage(AppPreferenceKey.faceIDEnabled) private var faceID = true
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @State private var currencyOptions = ProfileCurrencySupport.defaultCurrencyCodes
    @State private var showDeleteAccountError = false

    private var versionString: String {
        ProfileVersionSupport.versionString()
    }

    private var accountPresentation: ProfileAccountPresentation {
        ProfileAccountPresentation(user: appState.currentUser)
    }

    private var languageBinding: Binding<LocalizationManager.Language> {
        Binding(
            get: { LocalizationManager.shared.language },
            set: { LocalizationManager.shared.language = $0 }
        )
    }

    private var appAppearance: AppAppearance {
        AppAppearance(rawValue: appAppearanceRaw) ?? .system
    }

    private var appAppearanceBinding: Binding<AppAppearance> {
        Binding(
            get: { AppAppearance(rawValue: appAppearanceRaw) ?? .system },
            set: { appAppearanceRaw = $0.rawValue }
        )
    }

    private var pushPreferenceBinding: Binding<Bool> {
        Binding(
            get: { pushNotificationManager.isPushPreferenceEnabled },
            set: setPushPreference
        )
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.xxLarge) {
                    ProfileAccountSection(presentation: accountPresentation)

                    ProfileContactsSection()
                        .padding(.horizontal, AppSpacing.large)
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        AppSectionHeader(title: "section_preferences".localized)

                        VStack(spacing: 0) {
                            ProfileAppearanceSection(
                                appAppearance: appAppearance,
                                appAppearanceBinding: appAppearanceBinding,
                                languageBinding: languageBinding
                            )

                            AppRowSeparator(leadingInset: ProfileRowMetrics.separatorInset)

                            ProfilePaymentCurrencySection(
                                currencyOptions: currencyOptions,
                                preferredPayCurrencyCode: $preferredPayCurrencyCode
                            )

                            AppRowSeparator(leadingInset: ProfileRowMetrics.separatorInset)

                            ProfilePreferencesSection(
                                pushPreferenceEnabled: pushPreferenceBinding
                            )
                        }
                        .padding(.horizontal, AppSpacing.large)
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        AppSectionHeader(title: "section_security".localized)

                        ProfileSecuritySection(faceID: $faceID)
                            .padding(.horizontal, AppSpacing.large)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        AppSectionHeader(title: "section_legal_privacy".localized)

                        ProfileLegalSection()
                            .padding(.horizontal, AppSpacing.large)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        AppSectionHeader(title: "section_actions".localized)

                        ProfileActionsSection(logout: logout, deleteAccount: deleteAccount)
                            .padding(.horizontal, AppSpacing.large)
                            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }

                    ProfileVersionSection(versionString: versionString)
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .appBoundedScroll()
        }
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .alert(
            "action_failed_title".localized,
            isPresented: $showDeleteAccountError
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(appState.accountDeletionErrorMessage ?? "")
        }
        .task {
            applyStoredPreferences()
        }
    }

    private func applyStoredPreferences() {
        let parsedCurrencyOptions = ProfileCurrencySupport.currencyCodes(from: supportedCurrencyCodesStorage)
        currencyOptions = parsedCurrencyOptions
        pushNotificationManager.refreshAuthorizationStatus()
        preferredPayCurrencyCode = ProfileCurrencySupport.validatedPreferredPayCurrencyCode(
            preferredPayCurrencyCode,
            supportedCodes: parsedCurrencyOptions
        )
    }

    private func setPushPreference(_ enabled: Bool) {
        pushNotificationManager.setPushPreference(enabled, userInitiated: true)
    }

    private func logout() {
        Task { await appState.logout() }
    }

    private func deleteAccount() {
        Task {
            if await appState.deleteAccount() {
                AppHaptics.success()
            } else if appState.accountDeletionErrorMessage != nil {
                AppHaptics.error()
                showDeleteAccountError = true
            }
        }
    }
}
