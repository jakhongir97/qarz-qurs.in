import SwiftUI
import UserNotifications

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @AppStorage(AppPreferenceKey.faceIDEnabled) private var faceID = false
    @AppStorage(AppPreferenceKey.textScale) private var textScaleRaw = AppPreferenceDefaults.textScale
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @State private var currencyOptions = ProfileCurrencySupport.defaultCurrencyCodes
    @State private var showDeleteAccountError = false
    /// Drives the push to `EditNameView`. It lives here, not in
    /// `ProfileAccountSection` where the pencil is tapped, because the matching
    /// `.navigationDestination` has to hang off the `List` rather than off a row
    /// inside it — see the comment on that modifier below.
    @State private var isEditingName = false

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

    private var textScale: AppTextScale {
        AppTextScale(rawValue: textScaleRaw) ?? .system
    }

    // Binds the Profile control to the exact AppStorage key the root reads in
    // `.appTextScale`, so there is one source of truth — no second scaling path.
    private var textScaleBinding: Binding<AppTextScale> {
        Binding(
            get: { AppTextScale(rawValue: textScaleRaw) ?? .system },
            set: { textScaleRaw = $0.rawValue }
        )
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
        // Native inset-grouped settings, the platform pattern the child screens
        // (EditNameView, ContactsView) already use — grouping, hairlines, insets,
        // tap highlight, Dynamic Type and VoiceOver come for free, and the warm
        // surface is kept by hiding the system grouped background over ChatBackground.
        List {
            Section {
                ProfileAccountSection(
                    presentation: accountPresentation,
                    identityState: appState.identityProfileState,
                    identification: appState.currentUser?.identification,
                    requestIdentityVerification: appState.requestIdentityVerification,
                    isEditingName: $isEditingName
                )
                    // `.insetGrouped` already lays its own horizontal margin on
                    // every section, so adding `screenGutter` here inset the hero
                    // twice — it sat ~40pt from the edge while Contacts and
                    // Preferences sat at ~20pt, which is what made it read as a
                    // separate floating focus instead of the first card in one
                    // stack. Horizontal insets stay 0 so the hero shares the exact
                    // edges of the sections under it; only the vertical rhythm is
                    // ours to set.
                    .listRowInsets(EdgeInsets(
                        top: AppSpacing.small,
                        leading: 0,
                        bottom: AppSpacing.medium,
                        trailing: 0
                    ))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            Section {
                ProfileContactsSection()
            }
            .listRowBackground(AppColors.surface)

            Section("section_preferences".localized) {
                ProfileAppearanceRow(
                    appAppearance: appAppearance,
                    appAppearanceBinding: appAppearanceBinding
                )
                ProfileLanguageRow(languageBinding: languageBinding)
                ProfilePaymentCurrencySection(
                    currencyOptions: currencyOptions,
                    preferredPayCurrencyCode: $preferredPayCurrencyCode
                )
                ProfilePreferencesSection(
                    pushPreferenceEnabled: pushPreferenceBinding,
                    authorizationStatus: pushNotificationManager.authorizationStatus
                )
            }
            .listRowBackground(AppColors.surface)
            // Localized strings arrive fully cased (Core/DesignSystem.swift:161) —
            // `.insetGrouped` shouting them back as "НАСТРОЙКИ" mangles ru/uz and
            // disagrees with the Contacts screen one tap away, which cancels the
            // same default on every section it has.
            .textCase(nil)

            // The in-app text-size floor lives in its own clearly-named section:
            // the market skews older and many readers never touch the system
            // Accessibility settings, so the app offers the enlargement itself.
            Section("section_accessibility".localized) {
                ProfileTextScaleRow(
                    textScale: textScale,
                    textScaleBinding: textScaleBinding
                )
            }
            .listRowBackground(AppColors.surface)
            .textCase(nil)

            Section("section_security".localized) {
                ProfileSecuritySection(faceID: $faceID)
            }
            .listRowBackground(AppColors.surface)
            .textCase(nil)

            Section("section_legal_privacy".localized) {
                ProfileLegalSection()
            }
            .listRowBackground(AppColors.surface)
            .textCase(nil)

            Section {
                ProfileLogoutRow(logout: logout)
                ProfileDeleteAccountRow(deleteAccount: deleteAccount)
            }
            .listRowBackground(AppColors.surface)

            Section {
                ProfileVersionSection(versionString: versionString)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(ChatBackground())
        // Same warm hairlines the Contacts screen this pushes uses; without them
        // the two settings screens draw their separators in different greys.
        .listSectionSeparatorTint(AppColors.border)
        .listRowSeparatorTint(AppColors.border)
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.large)
        // The account hero's pencil pushes the name editor, but the destination
        // is registered HERE — on the `List`, one level outside it — and not on
        // the hero row where the flag is flipped. A `List` is a lazy container:
        // it builds a row only when that row needs to render, so a destination
        // declared inside one disappears from the NavigationStack's view the
        // moment the row scrolls off. iOS already logs it ("There's a misplaced
        // navigationDestination(isPresented:destination:) modifier presenting
        // EditNameView. It will be ignored in a future release."). This is the
        // nearest enclosing view that is always instantiated: `ProfileView` is
        // the root of the Profile tab's NavigationStack (Features/Main/
        // MainTabView.swift:75-77), so the stack can always see the destination.
        // Same placement `ContactsView` uses for its two pushes.
        .navigationDestination(isPresented: $isEditingName) {
            EditNameView()
        }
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
            appState.fetchMe(force: false)
        }
        // The one place the notification row can go stale is iOS Settings, and the
        // trip back from there is a scene reactivation, not a fresh `.task`. Without
        // this the row keeps claiming push is on for a user who just revoked it.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            pushNotificationManager.refreshAuthorizationStatus()
            appState.fetchMe(force: false)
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

    private func logout() async {
        await appState.logout()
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
