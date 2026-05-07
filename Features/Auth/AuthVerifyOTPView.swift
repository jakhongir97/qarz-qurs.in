import SwiftUI
import UIKit
#if canImport(MyIdSDK)
import MyIdSDK
#endif

struct VerifyOTPView: View {
    @ObservedObject var viewModel: AuthViewModel
    @EnvironmentObject var appState: AppState
    @StateObject private var myIDSDKBridge = MyIDSDKBridge()
    @State private var didAttemptAutoLaunch = false

    private var statusTitle: String {
        myIDSDKBridge.isRunning ? "Opening MyID" : "Ready to continue"
    }

    private var statusSubtitle: String {
        if myIDSDKBridge.isRunning {
            return "Follow the camera prompts in MyID. Qarz-Qurs will continue automatically when verification finishes."
        }
        return "We will open MyID securely to confirm your face and passport details."
    }

    var body: some View {
        AuthScaffold(step: 4, totalSteps: 6, showBackButton: true, onBack: { viewModel.goBack() }) { metrics in
            VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
                AuthHeroBadge(icon: "person.crop.circle.badge.checkmark", metrics: metrics)

                AuthTitleBlock(
                    title: "Verify your identity",
                    subtitle: "MyID will open for a quick face check. Keep your face in the frame and follow the prompts.",
                    metrics: metrics
                )

                AuthCard(metrics: metrics) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(AppColors.primary.opacity(0.14))
                                    .frame(width: 42, height: 42)

                                if myIDSDKBridge.isRunning {
                                    ProgressView()
                                        .tint(AppColors.primary)
                                } else {
                                    Image(systemName: "camera.viewfinder")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(AppColors.primary)
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(statusTitle)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(OnboardingColors.textPrimary)
                                Text(statusSubtitle)
                                    .font(.system(size: 12, weight: .medium))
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
            VStack(spacing: metrics.bottomSpacing) {
                AuthSecondaryButton(title: "Change details", metrics: metrics, action: changeDetails)

                AuthPrimaryButton(
                    title: myIDSDKBridge.isRunning ? "Opening MyID..." : "Continue",
                    isLoading: myIDSDKBridge.isRunning,
                    isEnabled: viewModel.myIDSDKSession != nil,
                    metrics: metrics,
                    action: launchMyIDSDK
                )
            }
        }
        .onAppear(perform: autoLaunchMyIDSDKIfNeeded)
        .onChange(of: viewModel.myIDSDKSession) { _ in
            autoLaunchMyIDSDKIfNeeded()
        }
    }

    private func changeDetails() {
        didAttemptAutoLaunch = false
        viewModel.goBack()
    }

    private func autoLaunchMyIDSDKIfNeeded() {
        guard !didAttemptAutoLaunch,
              !RuntimeEnvironment.isRunningTests,
              let sessionId = viewModel.myIDSDKSession?.sessionId else {
            return
        }

        didAttemptAutoLaunch = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            guard viewModel.currentStep == 4,
                  viewModel.myIDSDKSession?.sessionId == sessionId,
                  !myIDSDKBridge.isRunning else {
                return
            }
            launchMyIDSDK()
        }
    }

    private func launchMyIDSDK() {
        guard let session = viewModel.myIDSDKSession else {
            viewModel.setMyIDSDKError("Verification is not ready yet. Please try again.")
            return
        }

        dismissKeyboard()
        myIDSDKBridge.start(session: session) { result in
            switch result {
            case .success(let code):
                Analytics.track("auth_myid_sdk_succeeded")
                viewModel.setMyIDCode(from: code)
                Task { await viewModel.completeMyID(appState: appState) }
            case .failure(let error):
                let bridgeError = error as? MyIDSDKBridgeError
                viewModel.setMyIDSDKError(
                    ErrorMessageResolver.readableMessage(for: error),
                    code: bridgeError?.code
                )
            }
        }
    }
}

private struct MyIDSDKBridgeError: LocalizedError {
    let message: String
    var code: Int? = nil

    var errorDescription: String? { message }
}

#if canImport(MyIdSDK)
private final class MyIDSDKBridge: NSObject, ObservableObject, MyIdClientDelegate {
    @Published var isRunning = false
    private var completion: ((Result<String, Error>) -> Void)?

    @MainActor
    func start(session: MyIDSDKSession, completion: @escaping (Result<String, Error>) -> Void) {
        guard !isRunning else { return }

        let normalizedSessionId = session.sessionId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedSessionId.isEmpty else {
            completion(.failure(MyIDSDKBridgeError(message: "Missing MyID session id. Please restart verification.")))
            return
        }

        self.completion = completion
        isRunning = true

        let config = MyIdConfig()
        config.sessionId = normalizedSessionId
        let clientHash = normalizedConfigValue(session.clientHash)
        let clientHashId = normalizedConfigValue(session.clientHashId)
        guard let clientHash, let clientHashId else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(message: "Backend did not return required MyID SDK client hash values.")))
            return
        }
        guard let environment = resolvedEnvironment(from: session.environment) else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(message: "Backend did not return a valid MyID SDK environment.")))
            return
        }
        config.clientHash = clientHash
        config.clientHashId = clientHashId
        config.environment = environment
        config.entryType = .identification
        config.residency = .resident
        config.locale = .uzbek
        config.presentationStyle = .sheet
        config.showErrorScreen = true

        guard let presenter = topViewController(),
              presenter.view.window != nil else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(message: "Unable to open MyID SDK. Please try again.")))
            return
        }
        let presenterBounds = presenter.view.bounds
        guard presenterBounds.width.isFinite,
              presenterBounds.height.isFinite,
              presenterBounds.width > 1,
              presenterBounds.height > 1 else {
            isRunning = false
            self.completion = nil
            completion(.failure(MyIDSDKBridgeError(message: "MyID screen is not ready yet. Please try again.")))
            return
        }

        MyIdClient.start(withConfig: config, withDelegate: self)
    }

    func onSuccess(result: MyIdResult) {
        let code = result.code.trimmingCharacters(in: .whitespacesAndNewlines)
#if DEBUG
        print("[MyID SDK] success. Code bytes: \(code.utf8.count)")
#endif
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            guard !code.isEmpty else {
                self.finish(.failure(MyIDSDKBridgeError(message: "MyID finished without a verification code.")))
                return
            }
            self.finish(.success(code))
        }
    }

    func onError(exception: MyIdException) {
        let message = exception.message.trimmingCharacters(in: .whitespacesAndNewlines)
#if DEBUG
        print("[MyID SDK] error \(exception.code): \(message)")
#endif
        let fallbackMessage = exception.code == 103
            ? "MyID could not reach its service. Check the network connection and try again."
            : "MyID SDK failed."
        let resolvedMessage = message.isEmpty ? fallbackMessage : "MyID error \(exception.code): \(message)"
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.finish(.failure(MyIDSDKBridgeError(message: resolvedMessage, code: exception.code)))
        }
    }

    func onUserExited() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isRunning = false
            self.finish(.failure(MyIDSDKBridgeError(message: "MyID verification was cancelled.")))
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

    private func normalizedConfigValue(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func resolvedEnvironment(from rawValue: String?) -> MyIdEnvironment? {
        let normalized = rawValue?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        switch normalized {
        case "debug", "sandbox", "test", "testing":
            return .debug
        case "production", "prod":
            return .production
        default:
            return nil
        }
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
        completion(.failure(MyIDSDKBridgeError(message: "MyID SDK is not linked in this build.")))
    }
}
#endif
