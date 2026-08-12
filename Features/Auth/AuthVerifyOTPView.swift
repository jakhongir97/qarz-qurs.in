import SwiftUI
import UIKit
import OSLog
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
    /// See `AuthMyIDDetailsView.showsStepProgress`: the post-login sheet is an
    /// offer, not step 2 of 2 of anything.
    var showsStepProgress = true
    @EnvironmentObject var appState: AppState
    @StateObject private var myIDSDKBridge = MyIDSDKBridge()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var isCompletingMyID = false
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
            // A §2.5 refusal is terminal, and Back lands on a pre-filled step 3
            // whose Continue mints a brand-new MyID session — the one move the
            // contract says not to make. While one stands, Close is the only exit.
            showsStepProgress: showsStepProgress,
            isBackEnabled: !isBusy && !showsTerminalFailure,
            onBack: {
                guard !isBusy, !showsTerminalFailure else { return }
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

                // A §2.5 refusal ends with "use a different number or contact
                // support", and Back is disabled — so this is the only screen in the
                // app where the support instruction is the whole remaining advice.
                // It has to be reachable from here, not from a Profile the user
                // cannot get to.
                if showsTerminalFailure {
                    AuthSecondaryButton(
                        title: "auth_contact_support".localized,
                        metrics: metrics,
                        action: openSupport
                    )
                } else if let onSkip, viewModel.canSkipMyIDForNow {
                    // Not offered on a §2.5 terminal refusal: that wall means this
                    // phone belongs to a different verified person, and dropping
                    // such an account into the app would be answering an identity
                    // conflict by ignoring it. Support is the only move there.
                    //
                    // `canSkipMyIDForNow` is true throughout this step by
                    // construction — reaching it at all took a 201 from
                    // `myid/session`, which is what writes the legal acceptance the
                    // skipped session will be asked for. Stated rather than assumed,
                    // because the cost of being wrong is a permanently walled install
                    // (`AuthViewModel.canSkipMyIDForNow`).
                    AuthSecondaryButton(
                        title: "skip_for_now".localized,
                        metrics: metrics,
                        action: onSkip
                    )
                    .disabled(isBusy)
                    .opacity(isBusy ? 0.55 : 1)
                } else if !showsStepProgress {
                    // The post-login sheet (the one call site that hides the
                    // step counter) carries no `onSkip`, so without this its
                    // second screen was chevron-only too — a face scan with no
                    // stated way to decline it.
                    AuthSecondaryButton(
                        title: "skip_for_now".localized,
                        metrics: metrics,
                        action: onCancel
                    )
                    .disabled(isBusy)
                    .opacity(isBusy ? 0.55 : 1)
                }
            }
        }
        // The status card (opening → completing → problem/paused/ready) never
        // moves focus, so a VoiceOver user hears none of these transitions.
        // Speak the title plus its explanatory line whenever the state flips.
        .onChange(of: statusTitle) { title in
            AppAccessibility.announce("\(title). \(statusSubtitle)")
        }
    }

    private func openSupport() {
        Analytics.track("auth_myid_support_opened")
        openURL(ProfileLegalSupport.supportURL)
    }

    private func handlePrimaryAction() {
        didLeaveMyIDEarly = false
        if showsTerminalFailure {
            onCancel()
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

/// One launch owns the bridge at a time. Ending an attempt before beginning its
/// retry makes a late vendor callback harmless instead of letting it complete
/// the newer attempt.
struct MyIDSDKAttemptGate {
    private(set) var activeAttemptID: UUID?

    mutating func begin(_ id: UUID) -> Bool {
        guard activeAttemptID == nil else { return false }
        activeAttemptID = id
        return true
    }

    func contains(_ id: UUID) -> Bool {
        activeAttemptID == id
    }

    mutating func finish(_ id: UUID) -> Bool {
        guard activeAttemptID == id else { return false }
        activeAttemptID = nil
        return true
    }
}

#if canImport(MyIdSDK)
@MainActor
private final class MyIDSDKBridge: NSObject, ObservableObject {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "uz.qarz-qrus.in",
        category: "MyIDSDK"
    )
    // ponytail: This bounds presentation only; replace it with a vendor launch
    // acknowledgement if MyID adds one, without limiting the user's camera flow.
    private static let launchTimeoutNanoseconds: UInt64 = 20_000_000_000

    @Published var isRunning = false
    private var attemptGate = MyIDSDKAttemptGate()
    private var activeDelegate: MyIDSDKAttemptDelegate?
    private var completion: ((Result<String, Error>) -> Void)?
    private var launchWatchdog: Task<Void, Never>?
    private weak var presentedMyIDController: UIViewController?
    private weak var styledWindow: UIWindow?
    private var previousInterfaceStyle: UIUserInterfaceStyle = .unspecified
    private var launchStartedAt: TimeInterval = 0

    func start(session: MyIDSDKSession, completion: @escaping (Result<String, Error>) -> Void) {
        guard !isRunning else { return }

        if let failure = MyIDSDKSessionPolicy.launchFailure(for: session) {
            Self.logger.error(
                "launch rejected reason=\(failure.rawValue, privacy: .public)"
            )
            completion(.failure(MyIDSDKBridgeError(
                message: failure.messageKey.localized,
                reason: failure.rawValue
            )))
            return
        }

        let attemptID = UUID()
        guard attemptGate.begin(attemptID) else { return }

        self.completion = completion
        isRunning = true
        launchStartedAt = ProcessInfo.processInfo.systemUptime

        let resolvedEnvironment = MyIDSDKEnvironmentPolicy.resolved(session.environment)
        let environmentName = resolvedEnvironment == .production ? "production" : "debug"
        Self.logger.info(
            """
            launch start attempt=\(attemptID.uuidString, privacy: .public) \
            environment=\(environmentName, privacy: .public) \
            session_id_present=\(MyIDSDKSessionPolicy.normalized(session.sessionId) != nil, privacy: .public) \
            client_hash_present=\(MyIDSDKSessionPolicy.normalized(session.clientHash) != nil, privacy: .public) \
            client_hash_id_present=\(MyIDSDKSessionPolicy.normalized(session.clientHashId) != nil, privacy: .public)
            """
        )

        let config = MyIdConfig()
        config.sessionId = MyIDSDKSessionPolicy.normalized(session.sessionId)
        config.clientHash = MyIDSDKSessionPolicy.normalized(session.clientHash)
        config.clientHashId = MyIDSDKSessionPolicy.normalized(session.clientHashId)
        switch resolvedEnvironment {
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

        guard let presenter = topViewController() else {
            Self.logger.error(
                "presenter status attempt=\(attemptID.uuidString, privacy: .public) available=false"
            )
            finishAttempt(
                attemptID,
                result: .failure(MyIDSDKBridgeError(
                    message: "auth_myid_open_failed".localized,
                    reason: "presenter_unavailable"
                )),
                outcome: "presenter_unavailable"
            )
            return
        }

        let presenterWindow = presenter.view.window
        let presenterBounds = presenter.view.bounds
        let hasValidGeometry = presenterBounds.width.isFinite
            && presenterBounds.height.isFinite
            && presenterBounds.width > 1
            && presenterBounds.height > 1
        Self.logger.info(
            """
            presenter status attempt=\(attemptID.uuidString, privacy: .public) \
            available=true window_attached=\(presenterWindow != nil, privacy: .public) \
            geometry_valid=\(hasValidGeometry, privacy: .public) \
            being_presented=\(presenter.isBeingPresented, privacy: .public) \
            being_dismissed=\(presenter.isBeingDismissed, privacy: .public)
            """
        )

        guard let presenterWindow else {
            finishAttempt(
                attemptID,
                result: .failure(MyIDSDKBridgeError(
                message: "auth_myid_open_failed".localized,
                reason: "presenter_unavailable"
                )),
                outcome: "presenter_window_unavailable"
            )
            return
        }

        guard hasValidGeometry else {
            finishAttempt(
                attemptID,
                result: .failure(MyIDSDKBridgeError(
                    message: "auth_myid_screen_not_ready".localized,
                    reason: "presenter_geometry_invalid"
                )),
                outcome: "presenter_geometry_invalid"
            )
            return
        }

        let attemptDelegate = MyIDSDKAttemptDelegate(
            attemptID: attemptID,
            bridge: self
        )
        activeDelegate = attemptDelegate
        let sdkController = MyIdClient.buildMyIdViewController(
            withConfig: config,
            withDelegate: attemptDelegate,
            showCancelButton: true,
            shouldDismiss: false
        )
        sdkController.modalPresentationStyle = .pageSheet
        presentedMyIDController = sdkController

        adoptLightInterface(in: presenterWindow)
        armLaunchWatchdog(for: attemptID)
        presenter.present(sdkController, animated: true) { [weak self, weak sdkController] in
            guard let self, let sdkController else { return }
            self.confirmPresentation(of: sdkController, for: attemptID)
        }
        sdkController.presentationController?.delegate = attemptDelegate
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
        // The MyID SDK ships Latin Uzbek only, so Cyrillic maps onto it rather
        // than onto English — the passport screens stay in the reader's
        // language even though they cannot be in their script.
        case .uzbek, .uzbekCyrillic: return .uzbek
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

    fileprivate func receiveSuccess(_ rawCode: String, from attemptID: UUID) {
        guard attemptGate.contains(attemptID) else {
            logIgnoredCallback("success", from: attemptID)
            return
        }
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            finishAttempt(
                attemptID,
                result: .failure(MyIDSDKBridgeError(
                    message: "auth_myid_code_missing".localized,
                    reason: "sdk_callback_missing_code"
                )),
                outcome: "callback_missing_code"
            )
            return
        }
        finishAttempt(attemptID, result: .success(code), outcome: "success")
    }

    fileprivate func receiveError(code: Int, from attemptID: UUID) {
        guard attemptGate.contains(attemptID) else {
            logIgnoredCallback("error", from: attemptID)
            return
        }
        Self.logger.error(
            """
            vendor error attempt=\(attemptID.uuidString, privacy: .public) \
            code=\(code, privacy: .public) elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
        let fallbackMessage = code == 103
            ? "auth_myid_network_failed".localized
            : "auth_myid_failed".localized
        finishAttempt(
            attemptID,
            result: .failure(MyIDSDKBridgeError(
                message: fallbackMessage,
                reason: "sdk_callback_error",
                code: code
            )),
            outcome: "vendor_error"
        )
    }

    fileprivate func receiveUserExit(from attemptID: UUID, source: String) {
        guard attemptGate.contains(attemptID) else {
            logIgnoredCallback("user_exit", from: attemptID)
            return
        }
        Self.logger.info(
            """
            flow user exit attempt=\(attemptID.uuidString, privacy: .public) \
            source=\(source, privacy: .public) \
            elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
        finishAttempt(
            attemptID,
            result: .failure(MyIDSDKBridgeError(
                message: "auth_myid_cancelled".localized,
                reason: "sdk_user_exit"
            )),
            outcome: "user_exit"
        )
    }

    fileprivate func receiveEvent(
        _ eventName: String,
        rawValue: Int,
        from attemptID: UUID
    ) {
        guard attemptGate.contains(attemptID) else {
            logIgnoredCallback("event", from: attemptID)
            return
        }
        Self.logger.info(
            """
            vendor event attempt=\(attemptID.uuidString, privacy: .public) \
            name=\(eventName, privacy: .public) raw=\(rawValue, privacy: .public) \
            elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
        if eventName == "camera_open" {
            confirmLaunch(for: attemptID, source: "camera_open")
        }
    }

    private func armLaunchWatchdog(for attemptID: UUID) {
        launchWatchdog?.cancel()
        launchWatchdog = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: Self.launchTimeoutNanoseconds)
            } catch {
                return
            }
            self?.launchDidTimeOut(attemptID)
        }
    }

    private func confirmPresentation(
        of controller: UIViewController,
        for attemptID: UUID
    ) {
        guard attemptGate.contains(attemptID),
              presentedMyIDController === controller else {
            logIgnoredCallback("presentation_completion", from: attemptID)
            return
        }
        let isAttached = controller.presentingViewController != nil
            && controller.viewIfLoaded?.window != nil
        Self.logger.info(
            """
            presentation completed attempt=\(attemptID.uuidString, privacy: .public) \
            attached=\(isAttached, privacy: .public) \
            elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
        guard isAttached else {
            finishAttempt(
                attemptID,
                result: .failure(MyIDSDKBridgeError(
                    message: "auth_myid_open_failed".localized,
                    reason: "presentation_not_attached"
                )),
                outcome: "presentation_not_attached"
            )
            return
        }
        confirmLaunch(for: attemptID, source: "presentation_completion")
    }

    private func confirmLaunch(for attemptID: UUID, source: String) {
        guard attemptGate.contains(attemptID), launchWatchdog != nil else { return }
        launchWatchdog?.cancel()
        launchWatchdog = nil
        Self.logger.info(
            """
            launch confirmed attempt=\(attemptID.uuidString, privacy: .public) \
            source=\(source, privacy: .public) elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
    }

    private func launchDidTimeOut(_ attemptID: UUID) {
        guard attemptGate.contains(attemptID) else { return }
        Self.logger.error(
            """
            launch timeout attempt=\(attemptID.uuidString, privacy: .public) \
            elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )
        finishAttempt(
            attemptID,
            result: .failure(MyIDSDKBridgeError(
                message: "auth_myid_open_failed".localized,
                reason: "launch_timeout"
            )),
            outcome: "launch_timeout"
        )
    }

    private func finishAttempt(
        _ attemptID: UUID,
        result: Result<String, Error>,
        outcome: String
    ) {
        guard attemptGate.finish(attemptID) else {
            logIgnoredCallback(outcome, from: attemptID)
            return
        }

        launchWatchdog?.cancel()
        launchWatchdog = nil
        activeDelegate = nil
        let handler = completion
        completion = nil
        let controller = presentedMyIDController
        presentedMyIDController = nil
        Self.logger.info(
            """
            launch finished attempt=\(attemptID.uuidString, privacy: .public) \
            outcome=\(outcome, privacy: .public) elapsed_ms=\(self.elapsedMilliseconds(), privacy: .public)
            """
        )

        let complete = { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.restoreInterfaceStyle()
            handler?(result)
        }

        if let controller, controller.presentingViewController != nil {
            controller.dismiss(animated: true, completion: complete)
        } else {
            complete()
        }
    }

    private func logIgnoredCallback(_ callback: String, from attemptID: UUID) {
        Self.logger.notice(
            """
            ignored stale callback attempt=\(attemptID.uuidString, privacy: .public) \
            callback=\(callback, privacy: .public)
            """
        )
    }

    private func elapsedMilliseconds() -> Int {
        Int((ProcessInfo.processInfo.systemUptime - launchStartedAt) * 1_000)
    }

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

private final class MyIDSDKAttemptDelegate:
    NSObject,
    MyIdClientDelegate,
    UIAdaptivePresentationControllerDelegate
{
    let attemptID: UUID
    private weak var bridge: MyIDSDKBridge?

    init(attemptID: UUID, bridge: MyIDSDKBridge) {
        self.attemptID = attemptID
        self.bridge = bridge
    }

    func onSuccess(result: MyIdResult) {
        let code = result.code
        guard let bridge else { return }
        DispatchQueue.main.async { [weak bridge] in
            bridge?.receiveSuccess(code, from: self.attemptID)
        }
    }

    func onError(exception: MyIdException) {
        let code = exception.code
        guard let bridge else { return }
        DispatchQueue.main.async { [weak bridge] in
            bridge?.receiveError(code: code, from: self.attemptID)
        }
    }

    func onUserExited() {
        guard let bridge else { return }
        DispatchQueue.main.async { [weak bridge] in
            bridge?.receiveUserExit(from: self.attemptID, source: "vendor_callback")
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard let bridge else { return }
        DispatchQueue.main.async { [weak bridge] in
            bridge?.receiveUserExit(from: self.attemptID, source: "interactive_dismiss")
        }
    }

    func onEvent(event: MyIdEvent) {
        let rawValue = event.rawValue
        let name = Self.name(for: event)
        guard let bridge else { return }
        DispatchQueue.main.async { [weak bridge] in
            bridge?.receiveEvent(name, rawValue: rawValue, from: self.attemptID)
        }
    }

    private static func name(for event: MyIdEvent) -> String {
        switch event {
        case .cameraOpen: return "camera_open"
        case .faceInPosition: return "face_in_position"
        case .faceCaptured: return "face_captured"
        case .backendRequested: return "backend_requested"
        case .backendResponded: return "backend_responded"
        @unknown default: return "unknown"
        }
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
}
#endif
