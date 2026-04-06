import SwiftUI
import UIKit

extension MoneyChatPresentationSupport {
    static func refreshContentAndPayTargets(
        fetchContent: () async -> Void,
        fetchTargetOptions: () async -> Void
    ) async {
        async let content: Void = fetchContent()
        async let targets: Void = fetchTargetOptions()
        _ = await (content, targets)
    }

    static func scheduleRefresh(
        _ refresh: @escaping () async -> Void
    ) {
        Task {
            await refresh()
        }
    }

    static func presentPendingTargetedPayIfNeeded<Request>(
        pendingRequest: inout Request?,
        activeRequest: inout Request?,
        blockers: [Bool]
    ) {
        guard let pending = pendingRequest else { return }
        guard activeRequest == nil else { return }
        guard !blockers.contains(true) else { return }

        pendingRequest = nil
        activeRequest = pending
    }

    static func keyboardAnimationDuration(from notification: Notification) -> Double {
        let value = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber
        return value?.doubleValue ?? 0.25
    }

    static func isKeyboardVisibleFromFrame(_ notification: Notification) -> Bool {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return false
        }
        return keyboardFrame.minY < UIScreen.main.bounds.height
    }

    static func keyboardAnimation(from notification: Notification) -> Animation {
        let duration = keyboardAnimationDuration(from: notification)
        guard let rawValue = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue,
              let curve = UIView.AnimationCurve(rawValue: rawValue) else {
            return .easeOut(duration: duration)
        }

        switch curve {
        case .easeInOut:
            return .easeInOut(duration: duration)
        case .easeIn:
            return .easeIn(duration: duration)
        case .easeOut:
            return .easeOut(duration: duration)
        case .linear:
            return .linear(duration: duration)
        @unknown default:
            return .easeOut(duration: duration)
        }
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animated: Bool
    ) {
        scrollToBottom(
            anchorId: anchorId,
            using: scrollProxy,
            animation: animated ? .easeOut(duration: 0.2) : nil
        )
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animation: Animation?
    ) {
        let performScroll = {
            scrollProxy.scrollTo(anchorId, anchor: .bottom)
        }

        if let animation {
            withAnimation(animation) {
                performScroll()
            }
        } else {
            performScroll()
        }
    }
}
