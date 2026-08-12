import LocalAuthentication
import SwiftUI
import UIKit

@main
struct QarzQursApp: App {
    @UIApplicationDelegateAdaptor(QarzQursAppDelegate.self) private var appDelegate

    init() {
        AppPreferences.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }

}

final class QarzQursAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PushNotificationManager.shared.configure()

        if application.applicationState != .background,
           let userInfo = launchOptions?[.remoteNotification] as? [AnyHashable: Any] {
            Task { @MainActor in
                PushNotificationManager.shared.handleOpenedNotification(userInfo: userInfo)
            }
        }

        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushNotificationManager.shared.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        PushNotificationManager.shared.didFailToRegisterForRemoteNotifications(error: error)
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        Task { @MainActor in
            let result = PushNotificationManager.shared.handleBackgroundNotification(userInfo: userInfo)
            completionHandler(result)
        }
    }

}

private struct RootView: View {
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
    @AppStorage(AppPreferenceKey.textScale) private var textScaleRaw = AppPreferenceDefaults.textScale
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var isFaceIDEnabled = false
    @StateObject private var localizationManager = LocalizationManager.shared
    @StateObject private var appState = AppState()
    @StateObject private var appLockManager = AppLockManager.shared
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLaunch = true
    @State private var toolbarLogoFrame: CGRect? = nil
    @State private var showsPushPermissionPrimer = false

    init() {
        // The launch-argument overrides exist only for the screenshot rig and UI
        // tests, so they are compiled out of Release alongside the debug catalog
        // they serve — the shipped build has no path that skips the launch overlay.
#if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let shouldSkipLaunch =
            arguments.contains("-skip-launch-animation") ||
            arguments.contains("-ui-state-debug")
#else
        let shouldSkipLaunch = false
#endif
        _showLaunch = State(initialValue: !shouldSkipLaunch)
    }

    private var appAppearance: AppAppearance {
        AppAppearance(rawValue: appAppearanceRaw) ?? .system
    }

    private var textScale: AppTextScale {
        AppTextScale(rawValue: textScaleRaw) ?? .system
    }

    private var shouldForceMainTabsInDebug: Bool {
#if DEBUG
        ProcessInfo.processInfo.arguments.contains("-force-main-tabs-debug")
#else
        false
#endif
    }

    private var shouldShowMainTabs: Bool {
        shouldForceMainTabsInDebug || appState.shouldShowMainTabs
    }

    /// App lock guards the finished app, not a half-built signup. Keyed on
    /// `requiresAuthenticatedSession` it fired from the OTP step onward, where the
    /// session already counts as logged in — so leaving the app to look up the
    /// passport number step 3 asks for came back to a full-screen "App Locked"
    /// laid over an unfinished signup, with no account to unlock into.
    private var isAppLockEligible: Bool {
        appState.isOnboardingComplete
    }

    private var shouldProtectAuthenticatedContent: Bool {
        appLockManager.shouldProtectAuthenticatedContent(
            isLoggedIn: isAppLockEligible,
            isFaceIDEnabled: isFaceIDEnabled
        )
    }

    /// A momentary `.inactive` — Control Center, a call banner, a system permission
    /// alert — should obscure balances without pretending the app is locked, and only
    /// for people who actually asked for the protection. The full shield is reserved
    /// for `.background`, where it hides the app-switcher snapshot.
    ///
    /// Keyed on the tabs rather than on the session: onboarding has no balance to
    /// hide, and blurring it meant every system permission alert of the signup —
    /// notifications after the OTP, contacts on the last step — was answered over a
    /// deliberately unreadable copy of the card that explains the ask.
    private var isPrivacyVeilActive: Bool {
        scenePhase == .inactive
            && isFaceIDEnabled
            && appState.shouldShowMainTabs
            // Nothing to veil when the lock screen or the launch overlay already owns
            // the window.
            && !shouldProtectAuthenticatedContent
            && !showLaunch
    }

    /// The reason for notifications, put on screen before iOS raises its own alert.
    ///
    /// `POST /me/devices/register` used to sit behind `identity.verified`, so push
    /// setup — and therefore the OS prompt — was deferred to the very end of signup,
    /// where it landed over a restored MyID step with nothing said. The route is now
    /// plain phone-authenticated (`routes/api.php:148-159`, handoff §2.6), so the ask
    /// can happen at the first moment a token exists, which is where it makes sense
    /// to the person answering it. iOS asks once per install; there is no second try.
    ///
    /// Onboarding is never offered the primer — see the note over the last rule for
    /// why every one of its six steps is the wrong moment. The moment is the first
    /// frame after the session is complete, which covers both the account that just
    /// finished signing up and the returning `login()` that skips signup entirely.
    private var isPushPermissionPrimerWarranted: Bool {
#if DEBUG
        // The screenshot rig (`Scripts/capture_ui_state_screenshots.py:221`) and the
        // UI tests drive a seeded session on a simulator that has never answered the
        // notification alert, so the primer is warranted on every single frame they
        // capture. Compiled out of Release alongside the arguments themselves.
        guard !isPushPermissionPrimerSuppressedForDebugHarness else { return false }
#endif
        guard pushNotificationManager.needsPushPermissionRationale else { return false }
        guard appState.isLoggedIn else { return false }
        // Each of these owns the window while it is up, and a sheet raised behind one
        // is a sheet the user cannot see, cannot answer, and cannot get back.
        guard !showLaunch, !shouldProtectAuthenticatedContent else { return false }
        guard !appState.requiresLegalAcceptance else { return false }
        guard appState.identityVerificationRequest == nil else { return false }

        // NEVER during onboarding. Every one of the six steps is a form with a
        // keyboard — 1 phone, 2 SMS code, 3 the MyID passport and birth date,
        // 4 the MyID code, 5 the display name, 6 contacts sync — and a sheet over
        // any of them covers the field the person is typing into. `resumeStep <= 3`
        // put it over step 3, which is precisely the "prompt on a MyID screen"
        // this whole change exists to stop (handoff §0.0 ask 6): the gate moved
        // off MyID so the ask could happen at a better moment, not so it could
        // happen at the same bad one with a sheet in front of it.
        //
        // Step 6 is worse than it looks, too: contacts sync raises its own system
        // permission alert, and two permission asks back to back is how both get
        // declined.
        //
        // So the moment is the first frame of the app itself — signed in, nothing
        // half-filled, the rationale in front of the person before iOS asks its
        // once-per-install question. A returning `login()` lands here directly,
        // which is the case that used to get the raw alert with no rationale at all.
        //
        // One expression says all of that: `shouldShowMainTabs` is
        // `isOnboardingComplete`, true for `.authenticated` and nothing else
        // (`AppState.swift:46-53,73-75`). A separate `onboardingResumeStep == nil`
        // check read as a second condition but could never change the answer —
        // `onboardingResumeStep` is non-nil only for `.onboarding`, which already
        // fails this — so it was removed rather than left to imply a case that does
        // not exist.
        return appState.shouldShowMainTabs
    }

#if DEBUG
    private var isPushPermissionPrimerSuppressedForDebugHarness: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-ui-state-debug")
            || arguments.contains("-force-main-tabs-debug")
            || arguments.contains("-skip-launch-animation")
    }

    private var debugUIStateRoute: DebugUIStateRoute? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ui-state-debug") else {
            return nil
        }
        let nextIndex = arguments.index(after: index)
        guard nextIndex < arguments.endIndex else {
            return .catalog
        }
        return DebugUIStateRoute(rawValue: arguments[nextIndex]) ?? .catalog
    }
#endif

    @ViewBuilder
    private var rootContent: some View {
#if DEBUG
        if let debugUIStateRoute {
            DebugUIStateCatalogRootView(route: debugUIStateRoute)
        } else if shouldShowMainTabs {
            MainTabView()
                .transition(.opacity)
        } else {
            RequestOTPView()
                .transition(.opacity)
        }
#else
        if shouldShowMainTabs {
            MainTabView()
                .transition(.opacity)
        } else {
            RequestOTPView()
                .transition(.opacity)
        }
#endif
    }

    /// Kept mounted unconditionally. Branching on `shouldProtectAuthenticatedContent`
    /// here tore down and rebuilt the whole authenticated tree on every background
    /// transition, so each app switch reset the tab, popped the navigation stack and
    /// discarded typed drafts. Concealment is the job of the `.opacity` /
    /// `.allowsHitTesting` / `.accessibilityHidden` modifiers at the call site below,
    /// plus `AppPrivacyShield` for the `.background` snapshot.
    @ViewBuilder
    private var gatedRootContent: some View {
        rootContent
            .environmentObject(appState)
            .environment(\.authLaunchAnimationActive, showLaunch)
            .reviewPromptHost()
            .task { installReviewPromptMomentProvider() }
    }

    /// The review prompt's "is this a safe moment" answer, computed live at
    /// evaluation time. Mirrors the push-primer suppression set: launch overlay,
    /// app lock, legal gate, identity sheet and onboarding each own the window
    /// while they are up, and a rating dialog behind any of them is wasted (iOS
    /// budgets ~3 per year). The closure captures reference types only, so the
    /// values are read when a trigger fires, not when the provider is installed.
    private func installReviewPromptMomentProvider() {
        ReviewPromptCoordinator.shared.installMomentProvider { [weak appState] in
            guard let appState else {
                return .init(isSafeSurface: false, isSheetPresented: true)
            }
            let isFaceIDEnabled = UserDefaults.standard.bool(forKey: AppPreferenceKey.faceIDEnabled)
            let isLocked = AppLockManager.shared.shouldProtectAuthenticatedContent(
                isLoggedIn: appState.isOnboardingComplete,
                isFaceIDEnabled: isFaceIDEnabled
            )
            return .init(
                isSafeSurface: appState.isLoggedIn
                    && appState.shouldShowMainTabs
                    && !appState.requiresLegalAcceptance
                    && appState.identityVerificationRequest == nil
                    && !appState.isLaunchHeroActive
                    && !isLocked,
                isSheetPresented: ReviewPromptCoordinator.isAnySheetPresented()
            )
        }
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            gatedRootContent
                .opacity(shouldProtectAuthenticatedContent ? 0 : 1)
                .allowsHitTesting(!shouldProtectAuthenticatedContent)
                .accessibilityHidden(shouldProtectAuthenticatedContent)
                // Deliberately attached here rather than to the ZStack: the MyID
                // sheet below already claims the root's one `.sheet`, and two
                // presentations on the same view is how one of them silently
                // stops appearing.
                .sheet(isPresented: $showsPushPermissionPrimer) {
                    PushPermissionPrimerSheet(
                        onEnable: { answerPushPermissionPrimer(enabled: true) },
                        onDecline: { answerPushPermissionPrimer(enabled: false) }
                    )
                }

            // The app lock is NOT here any more, and cannot be: see
            // `AppProtectionOverlayWindow`. It is the one state that has to cover a
            // presented sheet, and nothing inside this ZStack can.
            if showLaunch {
                LaunchAnimationView(
                    heroTargetFrame: $toolbarLogoFrame,
                    heroEnabled: appState.requiresAuthenticatedSession,
                    onFinished: {
                        // remove overlay after it fades out
                        appState.isLaunchHeroActive = false
                        showLaunch = false
                    }
                )
                .transition(.opacity)
                .zIndex(40)
            }

            if appState.requiresLegalAcceptance && !showLaunch && !shouldProtectAuthenticatedContent {
                LegalReacceptanceView()
                    .environmentObject(appState)
                    .transition(.opacity)
                    .zIndex(20)
            }

            // A momentary interruption gets a blur instead of a blank screen: the
            // balances stop being readable over the user's shoulder, but the app
            // plainly stays where it was. Deliberately un-animated so it is in place
            // the instant the phase flips.
            if isPrivacyVeilActive {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .zIndex(90)
            }

            // Only the app-switcher snapshot needs the opaque cover. Blanking the app
            // for every `.inactive` also blanked it behind system alerts and Control
            // Center, which read as an app lock the user never turned on.
            //
            // Kept in the tree even though `AppProtectionOverlayWindow` covers the same
            // moment: this copy is laid out already and is therefore the one that is
            // certain to be on screen when the system takes the snapshot, and the
            // window's copy — which arrives with a fresh layout pass — is what extends
            // the cover over any presented sheet. Both are opaque, so the user sees one
            // cover either way; on a locked app the window's is the lock screen, which
            // hides just as much and names the state the app is in.
            if scenePhase == .background {
                AppPrivacyShield()
                    .transition(.opacity)
                    .zIndex(100)
            }
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.22),
            value: shouldShowMainTabs
        )
        .preferredColorScheme(appAppearance.colorScheme)
        // Applied after `preferredColorScheme` so the window resolves against the
        // appearance the user actually chose, not the device's.
        .appWindowBackground()
        .appTextScale(textScale)
        .environment(\.locale, Locale(identifier: localizationManager.language.rawValue))
        .tint(AppColors.primary)
        .toggleStyle(.appSwitch)
        .sheet(
            item: $appState.identityVerificationRequest,
            onDismiss: appState.identityVerificationSheetDidDismiss
        ) { _ in
            IdentityVerificationFlowView(
                onVerified: appState.finishIdentityVerification,
                onCancel: appState.cancelIdentityVerification
            )
            .environmentObject(appState)
        }
        // The hero needs one target rect, not a subscription to the logo's
        // geometry for the life of the app.
        //
        // Left open, this is a loop: Home publishes the logo's global frame from a
        // GeometryReader, this writes root `@State`, that re-evaluates the root
        // body, which re-lays out Home, which republishes — and every settle of the
        // nav bar during launch goes round again. AttributeGraph reports it as a
        // cycle, and the frames it is churning through are all the same rect the
        // animation already has.
        //
        // So: only while the overlay is still on screen, only once the rect is big
        // enough for `LaunchAnimationView` to use (it discards anything under 1pt
        // either way), and only when it actually differs.
        .onPreferenceChange(ToolbarLogoFrameKey.self) { frame in
            guard showLaunch else { return }
            guard let frame, frame.width > 1, frame.height > 1 else { return }
            guard toolbarLogoFrame != frame else { return }
            toolbarLogoFrame = frame
        }
        .onAppear {
            appState.isLaunchHeroActive = showLaunch
            appState.refreshContactsSyncReminder()
            appLockManager.prepareAtLaunch(
                isLoggedIn: isAppLockEligible,
                isFaceIDEnabled: isFaceIDEnabled
            )
            authenticatePendingRequestIfPossible()
            syncPushPermissionPrimer()
            syncProtectionOverlay()
        }
        // Every state the overlay window reads, so it can never be left standing over
        // an app the user has unlocked — or missing from one they have not.
        .onChange(of: shouldProtectAuthenticatedContent) { _ in
            syncProtectionOverlay()
        }
        .onChange(of: showLaunch) { _ in
            syncProtectionOverlay()
        }
        // Both directions are wanted. Rising presents the primer at the first moment
        // it can be answered; falling dismisses it the instant the answer lands, and
        // also retracts it if the launch overlay, the app lock or the legal gate takes
        // the window back before anyone touched it.
        .onChange(of: isPushPermissionPrimerWarranted) { _ in
            syncPushPermissionPrimer()
        }
        .onChange(of: scenePhase) { phase in
            appLockManager.handleScenePhaseChange(
                phase,
                isLoggedIn: isAppLockEligible,
                isFaceIDEnabled: isFaceIDEnabled
            )
            syncProtectionOverlay(phase: phase)
            if phase == .active {
                authenticatePendingRequestIfPossible()
            }
        }
        // `scenePhase` can lag UIKit while returning from the app switcher. This
        // notification closes that gap, while onAppear still covers a notification
        // that fired before the view subscribed during cold launch.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            authenticatePendingRequestIfPossible()
            // Retries a device-token sync that failed earlier in this session
            // (offline at launch, a 5xx). A no-op unless `/me` has proved the
            // session live and the stored token is still unsynced — onboarding no
            // longer enters into it, since the device routes came off the MyID gate.
            PushNotificationManager.shared.handleAppDidBecomeActive()
            // The permission can be granted or revoked in Settings while the app is
            // backgrounded, and that trip back is only a reactivation. Re-reading it
            // here is what keeps the primer from offering an ask iOS has an answer
            // to — and what lets Profile's row tell the truth on return.
            PushNotificationManager.shared.refreshAuthorizationStatus()
        }
        .onChange(of: appState.isOnboardingComplete) { isOnboardingComplete in
            appLockManager.handleSessionChange(
                isLoggedIn: isOnboardingComplete,
                isFaceIDEnabled: isFaceIDEnabled
            )
            authenticatePendingRequestIfPossible()
        }
        .onChange(of: isFaceIDEnabled) { enabled in
            appLockManager.handleFaceIDPreferenceChange(
                isFaceIDEnabled: enabled,
                isLoggedIn: isAppLockEligible
            )
            authenticatePendingRequestIfPossible()
        }
    }

    /// Runs alongside the launch overlay rather than after it so cold-start
    /// authentication and the brand animation don't add their delays together.
    private func authenticatePendingRequestIfPossible() {
        Task { @MainActor in
            // Recheck only when the task actually runs. The app may background
            // between a lifecycle callback and this scheduled main-actor turn.
            guard isAppLockEligible else { return }
            guard isFaceIDEnabled else { return }
            await appLockManager.authenticateIfRequested()
        }
    }

    /// Keeps `AppProtectionOverlayWindow` in step with the two states that must
    /// cover everything on screen, presented sheets included.
    ///
    /// `phase` is passed in from the `scenePhase` observer so the decision is made
    /// on the value that observer was handed rather than on whatever the
    /// environment has settled to.
    private func syncProtectionOverlay(phase reportedPhase: ScenePhase? = nil) {
        let phase = reportedPhase ?? scenePhase
        switch AppScreenProtection.resolve(
            phase: phase,
            shouldProtectAuthenticatedContent: shouldProtectAuthenticatedContent,
            isLaunchOverlayVisible: showLaunch
        ) {
        case .shield?:
            AppProtectionOverlayWindow.shared.show(.shield) {
                AppPrivacyShield()
                    // The overlay lives in its own `UIWindow`, which inherits nothing
                    // from the root's `preferredColorScheme`. Without this, a user who
                    // overrides the appearance against the device gets the inverted
                    // theme in the app-switcher card, since every colour in the shield
                    // is dynamic and would otherwise resolve against the device.
                    .preferredColorScheme(appAppearance.colorScheme)
            }
        case .lock?:
            // Read here, while the view is installed, so the escaping closures below
            // hold the objects themselves rather than re-reading property wrappers
            // from a copy of this struct. Same shape as the review-prompt provider.
            let manager = appLockManager
            let state = appState
            AppProtectionOverlayWindow.shared.show(.lock) {
                AppLockView(
                    manager: manager,
                    // `authenticatePendingRequestIfPossible`'s two guards are not
                    // repeated here: this view only exists while
                    // `shouldProtectAuthenticatedContent` is true, which is both of
                    // them. `authenticateIfRequested` still refuses a request that
                    // reaches it off-screen.
                    onUnlock: {
                        manager.requestManualAuthentication()
                        Task { await manager.authenticateIfRequested() }
                    },
                    // The escape hatch for a device that can evaluate no
                    // authentication policy: clearing the preference runs the normal
                    // preference-change path, which clears the lock state and drops
                    // this window. Written straight to the store `@AppStorage` reads
                    // — the root's own binding is not reachable from another window.
                    onDisableLock: {
                        UserDefaults.standard.set(false, forKey: AppPreferenceKey.faceIDEnabled)
                    },
                    onLogout: { await state.logout() }
                )
                // The chrome the root applies. A separate window inherits none of
                // it, and the lock screen must not be the one surface that ignores
                // the appearance, text size and language the user chose.
                .preferredColorScheme(appAppearance.colorScheme)
                .appTextScale(textScale)
                .environment(\.locale, Locale(identifier: localizationManager.language.rawValue))
                .tint(AppColors.primary)
            }
        case nil:
            AppProtectionOverlayWindow.shared.hide()
        }
    }

    private func syncPushPermissionPrimer() {
        let warranted = isPushPermissionPrimerWarranted
        guard showsPushPermissionPrimer != warranted else { return }
        showsPushPermissionPrimer = warranted
    }

    /// Records the answer and, for "Turn on", hands the ask to iOS. Everything the
    /// answer changes — the stored preference, `hasAnsweredPushRationale`, the
    /// authorization status — feeds `isPushPermissionPrimerWarranted`, so the sheet
    /// closes itself; setting `showsPushPermissionPrimer` here as well only keeps the
    /// dismissal from waiting on the async status read.
    private func answerPushPermissionPrimer(enabled: Bool) {
        showsPushPermissionPrimer = false
        pushNotificationManager.recordPushRationaleAnswer(enabled: enabled)
        Analytics.track(
            "push_rationale_answered",
            properties: [
                "enabled": enabled ? "true" : "false",
                "onboarding": appState.onboardingResumeStep != nil ? "true" : "false"
            ]
        )
    }

}

/// Which of the two full-screen protections must be up, or `nil` for neither.
///
/// The rule lives here, apart from the view, because the *order* of the two tests
/// is the whole of it: an active lock outranks the background shield. Asking about
/// `.background` first made a locked app that gets backgrounded swap its live
/// `AppLockView` for the shield and then build a third one on the way back — which
/// is exactly the rebuild `AppProtectionOverlayWindow.show` promises not to do,
/// and it resets any work the lock screen had in flight (a logout waiting on its
/// round trip). Both covers are opaque, so nothing leaks either way; the locked
/// app's snapshot now simply says the state it is actually in.
enum AppScreenProtection: Equatable {
    case lock
    case shield

    static func resolve(
        phase: ScenePhase,
        shouldProtectAuthenticatedContent: Bool,
        isLaunchOverlayVisible: Bool
    ) -> AppScreenProtection? {
        // The launch overlay is its own full-screen cover and the lock is not yet
        // prepared behind it, so the shield still takes a cold launch that
        // backgrounds mid-animation.
        if shouldProtectAuthenticatedContent, !isLaunchOverlayVisible {
            return .lock
        }
        if phase == .background {
            return .shield
        }
        return nil
    }
}

/// The two full-screen protections, hosted in their own `UIWindow` above
/// `UIWindow.Level.alert`.
///
/// They used to be siblings of `gatedRootContent` inside the root `ZStack`,
/// concealing it with the `.opacity` / `.allowsHitTesting` / `.accessibilityHidden`
/// trio that is still there. That trio cannot reach a presented sheet: a SwiftUI
/// `.sheet` is a UIKit modal owned by the hosting controller, so its content is not
/// a descendant of the presenter's view and no `zIndex` inside the root stack can
/// rise above it. A Pay sheet therefore stayed visible — and tappable — over "App
/// Locked", and rode into the app-switcher snapshot the shield exists to hide.
/// A separate window is the only presentation that sits above a modal.
@MainActor
private final class AppProtectionOverlayWindow {
    static let shared = AppProtectionOverlayWindow()

    private var window: UIWindow?
    private var content: AppScreenProtection?

    /// Idempotent: re-showing the content already up keeps the live view (and its
    /// state — a logout in flight, say) instead of rebuilding it. Which is only
    /// true as long as callers ask `AppScreenProtection.resolve` what to show, so
    /// that a locked app does not alternate between the two contents.
    func show<Body: View>(_ content: AppScreenProtection, _ body: () -> Body) {
        guard self.content != content || window == nil else { return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState != .unattached }) else { return }

        let host = UIHostingController(rootView: body())
        // Opaque from the first frame rather than clear: this window exists to
        // hide what is behind it, and a transparent moment before SwiftUI paints
        // is exactly the leak.
        host.view.backgroundColor = AppColors.backgroundUIColor
        let overlay = window ?? UIWindow(windowScene: scene)
        overlay.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        overlay.rootViewController = host
        overlay.isHidden = false
        // The shield has to be in place before the system takes the app-switcher
        // snapshot, which happens as the app finishes backgrounding — a fresh
        // window would otherwise wait for the next layout pass.
        overlay.layoutIfNeeded()
        window = overlay
        self.content = content
    }

    func hide() {
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
        content = nil
    }
}

private struct AppPrivacyShield: View {
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            // The neutral brand mark, not a padlock: this only hides the app-switcher
            // snapshot, so a lock glyph would claim a state the app is not in.
            QarzQursLogo(size: 72, variant: .icon, animateWordmark: false)
                .foregroundStyle(AppColors.primary)
        }
        .accessibilityHidden(true)
    }
}

private struct AppLockView: View {
    @ObservedObject var manager: AppLockManager
    let onUnlock: () -> Void
    let onDisableLock: () -> Void
    let onLogout: () async -> Void
    /// Overridable in previews/debug; defaults to a live LAContext check.
    var checkLockAvailability: () -> Bool = {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var isLoggingOut = false
    @State private var isLockAvailable = true

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: AppSpacing.xxLarge) {
                Spacer(minLength: AppSpacing.xxLarge)

                VStack(spacing: AppSpacing.large) {
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(width: 72, height: 72)
                        .background(AppColors.primarySoft, in: Circle())
                        .accessibilityHidden(true)

                    VStack(spacing: AppSpacing.small) {
                        Text("unlock_title".localized)
                            .font(.title2.bold())

                        Text("unlock_subtitle".localized)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let errorMessage = manager.errorMessage {
                        AppErrorBanner(message: errorMessage)
                            .accessibilityIdentifier("app_lock_error")
                    }
                }

                Spacer(minLength: AppSpacing.large)

                VStack(spacing: AppSpacing.medium) {
                    if isLockAvailable {
                        Button(action: onUnlock) {
                            HStack(spacing: AppSpacing.small) {
                                if manager.isAuthenticating {
                                    ProgressView()
                                        .tint(AppColors.onPrimary)
                                }
                                Text(manager.isAuthenticating ? "unlocking".localized : "unlock_now".localized)
                            }
                            .font(.headline)
                            .foregroundStyle(AppColors.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                        }
                        // The lock screen CTA uses the system control style so the
                        // glass owns hit testing as well as appearance on iOS 26.
                        .appPrimaryGlassButton()
                        .disabled(manager.isAuthenticating || isLoggingOut)
                        .accessibilityIdentifier("app_lock_unlock")
                    } else {
                        // This device can evaluate no policy, so "Unlock" could only
                        // fail forever. Offer the way out instead of leaving Logout as
                        // the single escape from a lock the user cannot satisfy.
                        // Same floating CTA slot as Unlock above — the two are
                        // mutually exclusive branches, so they must not render as
                        // two different kinds of button depending on whether the
                        // device can evaluate a biometric policy.
                        //
                        // The ink is pinned on the LABEL, exactly as Unlock does
                        // above. A `foregroundStyle` applied to the Button from
                        // outside is overridden by `.borderedProminent`'s own white
                        // label — the pre-iOS 26 fallback in
                        // `appPrimaryGlassButton()` — which on this palette in dark
                        // mode is white text on a white capsule, i.e. the only way
                        // out of a lock this device cannot satisfy, invisible.
                        Button(action: onDisableLock) {
                            Text("app_lock_turn_off".localized)
                                .font(.headline)
                                .foregroundStyle(AppColors.onPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                        }
                        .appPrimaryGlassButton()
                        .disabled(isLoggingOut)
                        .accessibilityIdentifier("app_lock_turn_off")

                        Text("app_lock_turn_off_hint".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button(role: .destructive) {
                        guard !isLoggingOut else { return }
                        isLoggingOut = true
                        Task {
                            await onLogout()
                            isLoggingOut = false
                        }
                    } label: {
                        // Full-width 44pt target: this sits right under the 50pt Unlock
                        // button, and a bare text hit area invites a mis-tap into logout.
                        Text("logout".localized)
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .disabled(manager.isAuthenticating || isLoggingOut)
                    .accessibilityIdentifier("app_lock_logout")
                }
            }
            .frame(maxWidth: 420)
            .padding(AppSpacing.xxLarge)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app_lock_screen")
        .onAppear(perform: refreshLockAvailability)
        // The user may set a device passcode in Settings while we are locked, so
        // re-check every time the app comes back to the foreground.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            refreshLockAvailability()
        }
    }

    private func refreshLockAvailability() {
        isLockAvailable = checkLockAvailability()
    }
}

/// The re-acceptance gate. It covers the whole window, so it is the entire app
/// for as long as `/me` reports `legal.acceptance_required`.
///
/// That makes its one CTA a single point of failure, and the CTA is not always
/// satisfiable: Accept posts `POST /legal/acceptances`, which lives inside the
/// server's `identity.verified` group (`routes/api.php:163-165`), so a session on a
/// phone-only token gets 403 every time and the install is finished. The signup
/// flow no longer hands out such a session — "Skip for now" is offered only after
/// `myid/session` has recorded the acceptance (`AuthViewModel.canSkipMyIDForNow`) —
/// but "no client build can produce this state" is not a property a full-window
/// modal should depend on. A server that adds a document while an account is in
/// any un-verifiable state reaches the same place.
///
/// So there is a second way out, and it is the app's own sign-out: it ends the
/// session, drops the user at the phone step, and leaves the account intact. It
/// cannot fail the way Accept can — `POST /logout` is phone-authenticated
/// (`routes/api.php:128`), and `AppState.logout` clears local state whatever the
/// server answers. Not a dismissal, though: the gate stays unskippable for the
/// ordinary case, where it is a real agreement a signed-in user has to read.
private struct LegalReacceptanceView: View {
    @EnvironmentObject private var appState: AppState
    @State private var hasAccepted = false
    @State private var isLoggingOut = false

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                        VStack(alignment: .leading, spacing: AppSpacing.small) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.title)
                                .foregroundStyle(AppColors.primary)
                                .accessibilityHidden(true)

                            Text("legal_updated_title".localized)
                                .font(.largeTitle.bold())
                                .foregroundStyle(.primary)

                            Text("legal_updated_subtitle".localized)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        VStack(spacing: AppSpacing.medium) {
                            ForEach(appState.requiredLegalDocuments) { document in
                                LegalDocumentReviewCard(document: document)
                            }
                        }

                        Toggle(isOn: $hasAccepted) {
                            Text(appState.requiredLegalDocuments.first?.display().acceptanceText ?? "legal_accept_fallback".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let error = appState.legalAcceptanceError {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(AppColors.error)
                        }
                    }
                    .padding(AppSpacing.xxLarge)
                    .padding(.top, AppSpacing.xxLarge)
                    .padding(.bottom, 110)
                }

                VStack(spacing: AppSpacing.small) {
                    Button {
                        Task { await appState.acceptRequiredLegalDocuments() }
                    } label: {
                        ZStack {
                            if appState.isAcceptingLegalDocuments {
                                ProgressView()
                                    .tint(AppColors.onPrimary)
                            } else {
                                Text("legal_accept_continue".localized)
                                    .font(.headline)
                            }
                        }
                    }
                    // The app's one CTA, not the system's: `.borderedProminent` re-tints
                    // itself per platform and has no disabled treatment of its own, so
                    // this gate rendered at a different height and shape from every other
                    // primary button and painted near-white text over whatever the
                    // framework chose while unticked. `isLoading` keeps the active fill
                    // during the in-flight moment, when the button is disabled but not dead.
                    .buttonStyle(.appPrimary(isLoading: appState.isAcceptingLegalDocuments))
                    .disabled(!hasAccepted || appState.isAcceptingLegalDocuments || isLoggingOut)
                    .accessibilityLabel("legal_accept_continue".localized)

                    // The escape. Same shape and reasoning as the one under the app
                    // lock (`AppLockView`): a full-window gate has to offer a way out
                    // that does not depend on the gate being satisfiable, and full
                    // width at 44pt because a bare text hit area directly under a
                    // primary CTA invites a mis-tap into sign-out.
                    Button(role: .destructive) {
                        guard !isLoggingOut else { return }
                        isLoggingOut = true
                        Task {
                            await appState.logout()
                            isLoggingOut = false
                        }
                    } label: {
                        Text("logout".localized)
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .disabled(appState.isAcceptingLegalDocuments || isLoggingOut)
                    .accessibilityIdentifier("legal_reacceptance_logout")
                }
                .padding(AppSpacing.xLarge)
                .background(.bar)
            }
        }
    }
}

private struct LegalDocumentReviewCard: View {
    let document: LegalDocument
    /// Same reason as `MyIDLegalDocumentSummary`: the rendering follows the
    /// reader's language, so the view has to be invalidated by it.
    @ObservedObject private var localization = LocalizationManager.shared

    /// Same rule as every other surface that renders an agreement: the
    /// reader's language when a pinned translation matches this exact text,
    /// the server's English otherwise.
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
