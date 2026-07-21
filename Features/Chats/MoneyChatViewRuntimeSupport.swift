import SwiftUI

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
