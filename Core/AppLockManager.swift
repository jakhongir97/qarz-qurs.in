import Foundation
import LocalAuthentication
import SwiftUI

@MainActor
final class AppLockManager: ObservableObject {
    static let shared = AppLockManager()

    @Published private(set) var isLocked = false
    @Published private(set) var isAuthenticating = false
    @Published private(set) var errorMessage: String?

    private let faceIDPreferenceKey = AppPreferenceKey.faceIDEnabled
    private var didPrepareAtLaunch = false

    private init() {}

    func prepareAtLaunch(isLoggedIn: Bool, isFaceIDEnabled: Bool) {
        guard !didPrepareAtLaunch else { return }
        didPrepareAtLaunch = true

        guard isLoggedIn, isFaceIDEnabled else {
            clearLockState()
            return
        }

        isLocked = true
    }

    func handleScenePhaseChange(
        _ phase: ScenePhase,
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool
    ) {
        guard isLoggedIn, isFaceIDEnabled else {
            return
        }

        if phase == .inactive || phase == .background {
            isLocked = true
        }
    }

    func handleSessionChange(
        isLoggedIn: Bool,
        isFaceIDEnabled: Bool
    ) {
        guard isLoggedIn, isFaceIDEnabled else {
            clearLockState()
            return
        }
    }

    func handleFaceIDPreferenceChange(
        isFaceIDEnabled: Bool,
        isLoggedIn: Bool
    ) {
        guard isLoggedIn else {
            clearLockState()
            return
        }

        if isFaceIDEnabled {
            isLocked = true
        } else {
            clearLockState()
        }
    }

    func authenticateIfNeeded() async {
        guard isLocked else { return }
        guard !isAuthenticating else { return }

        isAuthenticating = true
        errorMessage = nil

        let context = LAContext()
        context.localizedFallbackTitle = "unlock_use_passcode".localized

        var policyError: NSError?
        let canEvaluate = context.canEvaluatePolicy(
            .deviceOwnerAuthentication,
            error: &policyError
        )

        guard canEvaluate else {
            isAuthenticating = false
            UserDefaults.standard.set(false, forKey: faceIDPreferenceKey)
            isLocked = false
            errorMessage = "unlock_unavailable".localized
            return
        }

        do {
            let isAuthenticated = try await evaluate(
                context: context,
                reason: "unlock_required_reason".localized
            )
            isAuthenticating = false

            if isAuthenticated {
                isLocked = false
                errorMessage = nil
            } else {
                isLocked = true
                errorMessage = "unlock_failed".localized
            }
        } catch {
            isAuthenticating = false
            isLocked = true
            errorMessage = readableMessage(for: error)
        }
    }

    private func clearLockState() {
        isLocked = false
        isAuthenticating = false
        errorMessage = nil
    }

    private func evaluate(
        context: LAContext,
        reason: String
    ) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: success)
            }
        }
    }

    private func readableMessage(for error: Error) -> String {
        guard let authError = error as? LAError else {
            return "unlock_failed".localized
        }

        switch authError.code {
        case .userCancel, .appCancel, .systemCancel:
            return "unlock_cancelled".localized
        case .biometryLockout:
            return "unlock_biometry_locked".localized
        default:
            return "unlock_failed".localized
        }
    }
}
