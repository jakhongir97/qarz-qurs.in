import SwiftUI

private struct MoneyChatLifecycleModifier: ViewModifier {
    let scenePhase: ScenePhase
    let pendingNavigationID: UUID?
    let activatePushRoutingContext: () -> Void
    let applyInitialPushRouteIfNeeded: () -> Void
    let scheduleRefresh: () -> Void
    let handlePendingPushNavigation: () -> Void
    let refreshNow: () async -> Void

    func body(content: Content) -> some View {
        content
            .refreshable {
                await refreshNow()
            }
            .onAppear {
                activatePushRoutingContext()
                applyInitialPushRouteIfNeeded()
                scheduleRefresh()
            }
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    scheduleRefresh()
                }
            }
            .onChange(of: pendingNavigationID) { _ in
                handlePendingPushNavigation()
            }
    }
}

extension View {
    func moneyChatLifecycle(
        scenePhase: ScenePhase,
        pendingNavigationID: UUID?,
        activatePushRoutingContext: @escaping () -> Void,
        applyInitialPushRouteIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void,
        handlePendingPushNavigation: @escaping () -> Void,
        refreshNow: @escaping () async -> Void
    ) -> some View {
        modifier(
            MoneyChatLifecycleModifier(
                scenePhase: scenePhase,
                pendingNavigationID: pendingNavigationID,
                activatePushRoutingContext: activatePushRoutingContext,
                applyInitialPushRouteIfNeeded: applyInitialPushRouteIfNeeded,
                scheduleRefresh: scheduleRefresh,
                handlePendingPushNavigation: handlePendingPushNavigation,
                refreshNow: refreshNow
            )
        )
    }
}
