import SwiftUI
import UIKit
#if canImport(MyIdSDK)
import MyIdSDK
#endif

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    var step = 2
    var totalSteps = 2
    var onVerified: () -> Void = {}
    var onCancel: () -> Void = {}
    var onSkip: (() -> Void)? = nil
    @EnvironmentObject var appState: AppState
    @StateObject private var myIDSDKBridge = MyIDSDKBridge()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCompletingMyID = false
    @State private var showsLaunchEscape = false
    /// Backing out of the camera is a decision, not a failure, so it gets its
    /// own neutral state instead of the red error cluster.
    @State private var didLeaveMyIDEarly = false

    private var isBusy: Bool {
        myIDSDKBridge.isRunning || isCompletingMyID || viewModel.isLoading
    }

    // The status card, the red detail line, and the CTA must tell one story:
    // failure flips the whole cluster into an error state with a retry CTA,
    // and "Ready to continue" only appears when Continue is actually enabled.
    private var showsErrorState: Bool {
        guard !isBusy else { return false }
        return viewModel.errorMessage?.isEmpty == false
    }

    /// §2.5 answers the contract says not to retry. They look like an error but must not
    /// be dressed as one that a second tap could clear.
    private var showsTerminalFailure: Bool {
        !isBusy && viewModel.myIDTerminalFailure != nil
    }

    private var statusTitle: String {
        if isCompletingMyID || viewModel.isLoading {
            return "auth_completing_myid".localized
        }
        if myIDSDKBridge.isRunning {
            return "auth_opening_myid".localized
        }
        if showsTerminalFailure {
            return "auth_myid_blocked_title".localized
        }
        if showsErrorState {
            return "auth_myid_problem_title".localized
        }
        if didLeaveMyIDEarly {
            return "auth_myid_paused_title".localized
        }
        if viewModel.myIDSDKSession == nil {
            return "auth_myid_waiting_title".localized
        }
        return "auth_ready_to_continue".localized
    }

    private var statusSubtitle: String {
        if isBusy {
            return "auth_myid_camera_instructions".localized
        }
        if showsTerminalFailure {
            return "auth_myid_blocked_subtitle".localized
        }
        if showsErrorState {
            return "auth_myid_problem_subtitle".localized
        }
        if didLeaveMyIDEarly {
            return "auth_myid_paused_subtitle".localized
        }
        return "auth_myid_secure_explanation".localized
    }

    @ViewBuilder
    private var statusGlyph: some View {
        let name = showsErrorState ? "exclamationmark.triangle.fill" : "camera.viewfinder"
        let image = Image(systemName: name)
            .font(.headline.weight(.bold))
            .foregroundStyle(showsErrorState ? AppColors.error : AppColors.primary)

        if #available(iOS 17, *), !reduceMotion {
            image
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: showsErrorState)
        } else {
            image
        }
    }

    private var primaryActionTitle: String {
        if isCompletingMyID {
            return "auth_completing_myid".localized
        }
        if isBusy {
            return "auth_opening_myid_progress".localized
        }
        if showsTerminalFailure {
            return "close".localized
        }
        if showsErrorState {
            return "retry".localized
        }
        return "continue".localized
    }

    var body: some View {
        AuthScaffold(
            step: step,
            totalSteps: totalSteps,
            // Keep the control mounted and visibly disabled while the SDK or
            // the completion call owns the screen: removing it collapsed the
            // header and left no orientation at all.
            showBackButton: true,
            isBackEnabled: !isBusy,
            onBack: {
                guard !isBusy else { return }
                viewModel.goBack()
            }
        ) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.crop.circle.badge.checkmark", metrics: metrics)

                AuthTitleBlock(
                    title: "auth_verify_identity".localized,
                    subtitle: "auth_verify_identity_subtitle".localized,
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill((showsErrorState ? AppColors.error : AppColors.primary).opacity(0.14))
                                    .frame(width: 42, height: 42)

                                if isBusy {
                                    ProgressView()
                                        .tint(AppColors.primary)
                                } else {
                                    // One glyph that morphs between states so tint
                                    // and symbol move together: an error visibly
                                    // bounces the triangle in rather than hard-cutting.
                                    statusGlyph
                                }
                            }
                            .animation(reduceMotion ? nil : AppMotion.standard, value: showsErrorState)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(statusTitle)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(OnboardingColors.textPrimary)
                                Text(statusSubtitle)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(OnboardingColors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                        }
                    }
                }

                AuthErrorText(viewModel.errorMessage)
            }
        } bottom: { metrics in
            VStack(spacing: AppSpacing.small) {
                AuthPrimaryButton(
                    title: primaryActionTitle,
                    // One indicator per process: the status card already spins.
                    // A second spinner in the pill reads as two things happening.
                    isLoading: false,
                    isEnabled: (viewModel.myIDSDKSession != nil || showsErrorState || showsTerminalFailure) && !isBusy,
                    metrics: metrics,
                    action: handlePrimaryAction
                )

                if onSkip != nil {
                    AuthSecondaryButton(
                        title: "skip_for_now".localized,
                        metrics: metrics,
                        action: skipMyID
                    )
                    .disabled(isBusy)
                    .opacity(isBusy ? 0.55 : 1)
                }

                if showsLaunchEscape {
                    AuthSecondaryButton(
                        title: "auth_myid_stop_waiting".localized,
                        metrics: metrics,
                        action: abandonMyIDLaunch
                    )
                    .transition(.opacity)
                }
            }
        }
        .task(id: myIDSDKBridge.isRunning) { await armLaunchEscape() }
        // The status card (opening → completing → problem/paused/ready) never
        // moves focus, so a VoiceOver user hears none of these transitions.
        // Speak the title plus its explanatory line whenever the state flips.
        .onChange(of: statusTitle) { title in
            AppAccessibility.announce("\(title). \(statusSubtitle)")
        }
    }

    /// While the SDK is running it owns the screen, so every control here is
    /// disabled — and if its sheet never actually presents, the step becomes a
    /// dead end with no message and no way back. This escape lives in the
    /// bottom bar, underneath the sheet whenever there is one, so it is only
    /// reachable in exactly that stuck case.
    private func armLaunchEscape() async {
        guard myIDSDKBridge.isRunning else {
            showsLaunchEscape = false
            return
        }
        try? await Task.sleep(nanoseconds: 20_000_000_000)
        guard !Task.isCancelled, myIDSDKBridge.isRunning else { return }
        withAnimation(AppMotion.standard) { showsLaunchEscape = true }
    }

    private func abandonMyIDLaunch() {
        showsLaunchEscape = false
        // The pending callback is deliberately kept alive: if the sheet was in
        // fact running and answers late, that real result must still land
        // rather than be dropped on the floor.
        myIDSDKBridge.abandonLaunch()
        viewModel.setMyIDSDKError(
            "auth_myid_open_failed".localized,
            reason: "launch_escape_used"
        )
    }

    private func skipMyID() {
        guard !isBusy else { return }
        viewModel.errorMessage = nil
        onSkip?()
    }

    private func handlePrimaryAction() {
        didLeaveMyIDEarly = false
        if showsTerminalFailure {
            if let onSkip {
                onSkip()
            } else {
                onCancel()
            }
            return
        }
        if showsErrorState {
            viewModel.errorMessage = nil
            // The failure may have invalidated the session; rebuild it from
            // the details step instead of relaunching into a dead session.
            if viewModel.myIDSDKSession == nil {
                viewModel.go(to: 3)
                return
            }
        }
        launchMyIDSDK()
    }

    private func launchMyIDSDK() {
        guard !isBusy else { return }
        guard let session = viewModel.myIDSDKSession else {
            viewModel.setMyIDSDKError(
                "auth_verification_not_ready".localized,
                reason: "missing_session_payload"
            )
            return
        }

        dismissKeyboard()
        myIDSDKBridge.start(session: session) { result in
            switch result {
            case .success(let code):
                Analytics.track("auth_myid_sdk_succeeded")
                viewModel.setMyIDCode(from: code)
                isCompletingMyID = true
                Task { @MainActor in
                    let completed = await viewModel.completeMyID(appState: appState)
                    isCompletingMyID = false
                    if completed {
                        onVerified()
                    }
                }
            case .failure(let error):
                let bridgeError = error as? MyIDSDKBridgeError
                // Closing the camera on purpose is not a failure: it leaves the
                // card in its normal viewfinder/primary look with a "continue
                // when you're ready" line, no red, no retry framing.
                if bridgeError?.reason == "sdk_user_exit" {
                    Analytics.track("auth_myid_sdk_user_exited")
                    viewModel.errorMessage = nil
                    withAnimation(AppMotion.standard) { didLeaveMyIDEarly = true }
                    return
                }
                didLeaveMyIDEarly = false
                // The bridge builds its own already-localized sentence for every
                // MyID failure it can name (code missing, sheet could not open,
                // screen not ready, launch rejected, ...). ErrorMessageResolver
                // only understands URLError and APIError and deliberately refuses
                // to trust a foreign error's errorDescription, so handing it a
                // MyIDSDKBridgeError threw all seven sentences away and told the
                // user to check a connection that is fine. Prefer the bridge's
                // own copy and keep the resolver for genuinely foreign errors.
                viewModel.setMyIDSDKError(
                    bridgeError?.message ?? ErrorMessageResolver.readableMessage(for: error),
                    code: bridgeError?.code,
                    reason: bridgeError?.reason ?? "unknown_bridge_error"
                )
            }
        }
    }
}

private struct MyIDSDKBridgeError: LocalizedError {
    let message: String
    let reason: String
    var code: Int? = nil

    var errorDescription: String? { message }
}

#if canImport(MyIdSDK)
private final class MyIDSDKBridge: NSObject, ObservableObject, MyIdClientDelegate {
    @Published var isRunning = false
    private var completion: ((Result<String, Error>) -> Void)?
    private weak var styledWindow: UIWindow?
    private var previousInterfaceStyle: UIUserInterfaceStyle = .unspecified

    @MainActor
    func start(session: MyIDSDKSession, completion: @escaping (Result<String, Error>) -> Void) {
        guard !isRunning else { return }

        if let failure = MyIDSDKSessionPolicy.launchFailure(for: session) {
#if DEBUG
            print("[MyID SDK] launch rejected: \(failure.rawValue)")
#endif
            completion(.failure(MyIDSDKBridgeError(
                message: failure.messageKey.localized,
                reason: failure.rawValue
            )))
            return
        }

        self.completion = completion
        isRunning = true

        let config = MyIdConfig()
        config.sessionId = MyIDSDKSessionPolicy.normalized(session.sessionId)
        config.clientHash = MyIDSDKSessionPolicy.normalized(session.clientHash)
        config.clientHashId = MyIDSDKSessionPolicy.normalized(session.clientHashId)
        switch MyIDSDKEnvironmentPolicy.resolved(session.environment) {
        case .debug:
            config.environment = .debug
        case .production:
            config.environment = .production
        case nil:
            assertionFailure("The MyID environment was validated before SDK configuration.")
            config.environment = .debug
        }
        config.entryType = .identification
        config.residency = .resident
        // The identity check is the most sensitive screen of onboarding; it has
        // to arrive in the language the rest of the app is speaking.
        config.locale = Self.sdkLocale(for: LocalizationManager.shared.language)
        config.presentationStyle = .sheet
        config.showErrorScreen = true
        config.appearance = Self.sdkAppearance()

        guard let presenter = topViewController(),
              let presenterWindow = presenter.view.window else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(
                message: "auth_myid_open_failed".localized,
                reason: "presenter_unavailable"
            )))
            return
        }
        let presenterBounds = presenter.view.bounds
        guard presenterBounds.width.isFinite,
              presenterBounds.height.isFinite,
              presenterBounds.width > 1,
              presenterBounds.height > 1 else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(
                message: "auth_myid_screen_not_ready".localized,
                reason: "presenter_geometry_invalid"
            )))
            return
        }

        adoptLightInterface(in: presenterWindow)
        MyIdClient.start(withConfig: config, withDelegate: self)
    }

    /// Hands the screen back to the app without tearing down the pending
    /// callback. `MyIdClient.start` reports nothing until the flow ends, so a
    /// presentation that silently fails would otherwise pin the step in its
    /// busy state forever.
    @MainActor
    func abandonLaunch() {
        guard isRunning else { return }
        isRunning = false
        restoreInterfaceStyle()
    }

    /// The vendor sheet has no dark surface — its pages are white in both
    /// modes — so in dark mode the handoff was a near-black screen cutting to
    /// a full-white one. Taking the whole window light for the length of the
    /// flow makes it read as one deliberate light surface, and the fade means
    /// the switch is seen rather than flashed. Reverted the moment the SDK
    /// hands the screen back.
    private func adoptLightInterface(in window: UIWindow) {
        guard styledWindow == nil else { return }
        styledWindow = window
        previousInterfaceStyle = window.overrideUserInterfaceStyle
        guard window.traitCollection.userInterfaceStyle == .dark else { return }
        UIView.transition(
            with: window,
            duration: 0.22,
            options: .transitionCrossDissolve,
            animations: { window.overrideUserInterfaceStyle = .light }
        )
    }

    /// Called on the main thread from every terminal path of the flow.
    private func restoreInterfaceStyle() {
        guard let window = styledWindow else { return }
        styledWindow = nil
        let restored = previousInterfaceStyle
        previousInterfaceStyle = .unspecified
        guard window.overrideUserInterfaceStyle != restored else { return }
        // No cross-dissolve here: the SDK is animating its own dismissal over
        // this window, and a snapshot transition would freeze that slide.
        window.overrideUserInterfaceStyle = restored
    }

    private static func sdkLocale(for language: LocalizationManager.Language) -> MyIdLocale {
        switch language {
        case .uzbek: return .uzbek
        case .russian: return .russian
        case .english: return .english
        }
    }

    /// The SDK ships an off-palette (purple) accent and exposes no surface
    /// token, so its pages stay white in both modes. Resolving our tokens
    /// against the light trait keeps the handoff legible on that white while
    /// still replacing the foreign accent with the product's own. The app
    /// itself goes light for the duration (`adoptLightInterface`) so the two
    /// surfaces match instead of colliding.
    private static func sdkAppearance() -> MyIdAppearance {
        let lightTraits = UITraitCollection(userInterfaceStyle: .light)
        func onWhite(_ color: Color) -> UIColor {
            UIColor(color).resolvedColor(with: lightTraits)
        }

        let appearance = MyIdAppearance()
        appearance.colorPrimary = onWhite(AppColors.primary)
        appearance.colorOnPrimary = onWhite(AppColors.onPrimary)
        appearance.colorError = onWhite(AppColors.error)
        appearance.colorOnError = onWhite(AppColors.onPrimary)
        appearance.colorSuccess = onWhite(AppColors.success)
        appearance.colorOutline = onWhite(AppColors.border)
        appearance.colorDivider = onWhite(AppColors.border)
        appearance.colorButtonContainer = onWhite(AppColors.primary)
        appearance.colorButtonContent = onWhite(AppColors.onPrimary)
        appearance.colorButtonContainerDisabled = onWhite(AppColors.tertiaryBackground)
        appearance.colorButtonContentDisabled = onWhite(AppColors.textSecondary)
        appearance.colorScanButtonContainer = onWhite(AppColors.primary)
        appearance.buttonCornerRadius = Float(AppRadius.medium)
        return appearance
    }

    func onSuccess(result: MyIdResult) {
        let code = result.code.trimmingCharacters(in: .whitespacesAndNewlines)
#if DEBUG
        print("[MyID SDK] success. Code bytes: \(code.utf8.count)")
#endif
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.restoreInterfaceStyle()
            guard !code.isEmpty else {
                self.finish(.failure(MyIDSDKBridgeError(
                    message: "auth_myid_code_missing".localized,
                    reason: "sdk_callback_missing_code"
                )))
                return
            }
            self.finish(.success(code))
        }
    }

    func onError(exception: MyIdException) {
#if DEBUG
        print("[MyID SDK] error code: \(exception.code)")
#endif
        let fallbackMessage = exception.code == 103
            ? "auth_myid_network_failed".localized
            : "auth_myid_failed".localized
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.restoreInterfaceStyle()
            self.finish(.failure(MyIDSDKBridgeError(
                message: fallbackMessage,
                reason: "sdk_callback_error",
                code: exception.code
            )))
        }
    }

    func onUserExited() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.restoreInterfaceStyle()
            self.finish(.failure(MyIDSDKBridgeError(
                message: "auth_myid_cancelled".localized,
                reason: "sdk_user_exit"
            )))
        }
    }

    func onEvent(event: MyIdEvent) {
#if DEBUG
        print("[MyID SDK] event: \(event.rawValue)")
#endif
    }

    private func finish(_ result: Result<String, Error>) {
        let handler = completion
        completion = nil
        handler?(result)
    }

    @MainActor
    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }

        let rootController = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController

        return topViewController(from: rootController)
    }

    @MainActor
    private func topViewController(from root: UIViewController?) -> UIViewController? {
        if let navigationController = root as? UINavigationController {
            return topViewController(from: navigationController.visibleViewController)
        }

        if let tabBarController = root as? UITabBarController {
            return topViewController(from: tabBarController.selectedViewController)
        }

        if let presentedController = root?.presentedViewController {
            return topViewController(from: presentedController)
        }

        return root
    }
}
#else
private final class MyIDSDKBridge: ObservableObject {
    @Published var isRunning = false

    func start(session: MyIDSDKSession, completion: @escaping (Result<String, Error>) -> Void) {
        completion(.failure(MyIDSDKBridgeError(
            message: "auth_myid_not_linked".localized,
            reason: "sdk_not_linked"
        )))
    }

    @MainActor
    func abandonLaunch() {
        isRunning = false
    }
}
#endif
