import Foundation

enum MoneyChatWorkflowSupport {
    static func scheduleRefresh(
        _ refresh: @escaping @Sendable () async -> Void
    ) {
        MoneyChatPresentationSupport.scheduleRefresh {
            await refresh()
        }
    }

    @discardableResult
    static func applyInitialPushRouteIfNeeded(
        didConsumeInitialPushRoute: inout Bool,
        initialPushRoute: PushNotificationRoute?,
        applyPushRoute: (PushNotificationRoute) -> Void
    ) -> Bool {
        guard !didConsumeInitialPushRoute else { return false }
        didConsumeInitialPushRoute = true

        guard let initialPushRoute else { return false }
        applyPushRoute(initialPushRoute)
        return true
    }

    @discardableResult
    static func handlePendingPushNavigation(
        pendingChatNavigation: PendingChatNavigation?,
        expectedContext: ScopeContext,
        consumePendingNavigation: (UUID) -> Void,
        applyPushRoute: (PushNotificationRoute) -> Void
    ) -> Bool {
        guard let pendingChatNavigation else { return false }
        guard pendingChatNavigation.context == expectedContext else { return false }

        applyPushRoute(pendingChatNavigation.route)
        consumePendingNavigation(pendingChatNavigation.id)
        return true
    }

    @discardableResult
    static func applyPushRoute<NavigationTarget>(
        _ route: PushNotificationRoute,
        expectedContext: ScopeContext,
        resolveNavigationTarget: (PushNotificationEntityKind, Int) -> NavigationTarget?,
        navigate: (NavigationTarget) -> Void,
        refresh: () -> Void
    ) -> Bool {
        guard route.context == expectedContext else { return false }

        if let entity = route.entity,
           let entityId = entity.id,
           let navigationTarget = resolveNavigationTarget(entity.kind, entityId) {
            navigate(navigationTarget)
        }

        refresh()
        return true
    }

    static func presentPendingTargetedPayIfNeeded<Request>(
        pendingRequest: inout Request?,
        activeRequest: inout Request?,
        blockers: [Bool]
    ) {
        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingRequest,
            activeRequest: &activeRequest,
            blockers: blockers
        )
    }

    @discardableResult
    static func completeIntentSubmission(
        _ outcome: ChatIntentSubmitOutcome,
        draftMessage: inout String,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?,
        isSubmittingIntent: inout Bool,
        refreshOnSuccess: () -> Void
    ) -> Bool {
        MoneyChatIntentSupport.completeSubmission(
            outcome,
            draftMessage: &draftMessage,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent,
            refreshOnSuccess: refreshOnSuccess
        )
    }
}
