import XCTest
import UIKit
import UserNotifications
@testable import Qarz_Qurs

/// The §1.2 guard logic, pinned: the coordinator decides *eligibility* and the
/// OS decides visibility, so every rule that keeps the ask polite lives here —
/// once per version, three per rolling year, never near an error, never during
/// onboarding, never over a sheet, and a refused ask burns nothing.
@MainActor
final class ReviewPromptCoordinatorTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "ReviewPromptCoordinatorTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeCoordinator(
        version: String = "1.0.0",
        now: @escaping () -> Date = Date.init
    ) -> ReviewPromptCoordinator {
        ReviewPromptCoordinator(defaults: defaults, appVersion: version, now: now)
    }

    private var safeMoment: ReviewPromptCoordinator.Moment {
        .init(isSafeSurface: true, isSheetPresented: false)
    }

    // MARK: - The happy path

    func testEligibleTriggerPromptsAndRecords() {
        let coordinator = makeCoordinator()

        XCTAssertTrue(coordinator.evaluateAndRecord(.cashConfirmed, moment: safeMoment))
        XCTAssertEqual(coordinator.promptRequestCount, 1)
        XCTAssertEqual(
            defaults.string(forKey: AppPreferenceKey.reviewPromptLastVersion),
            "1.0.0"
        )
        XCTAssertEqual(
            (defaults.array(forKey: AppPreferenceKey.reviewPromptDates) as? [Double])?.count,
            1
        )
    }

    // MARK: - Once per version

    func testSecondPromptForSameVersionIsRefused() {
        let coordinator = makeCoordinator()

        XCTAssertTrue(coordinator.evaluateAndRecord(.agreementSigned, moment: safeMoment))
        XCTAssertFalse(coordinator.evaluateAndRecord(.expenseReviewCompleted, moment: safeMoment))
        XCTAssertEqual(coordinator.promptRequestCount, 1)
    }

    func testNewVersionIsEligibleAgain() {
        XCTAssertTrue(makeCoordinator(version: "1.0.0")
            .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
        XCTAssertTrue(makeCoordinator(version: "1.1.0")
            .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
    }

    // MARK: - Three per rolling year

    func testFourthPromptInsideTheYearIsRefused() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        // Three prompts across three versions, weeks apart, inside one year.
        for (index, version) in ["1.0", "1.1", "1.2"].enumerated() {
            let at = base.addingTimeInterval(TimeInterval(index) * 7 * 24 * 3600)
            XCTAssertTrue(makeCoordinator(version: version, now: { at })
                .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
        }

        let fourth = base.addingTimeInterval(30 * 24 * 3600)
        XCTAssertFalse(makeCoordinator(version: "1.3", now: { fourth })
            .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
    }

    func testPromptsOlderThanAYearStopCounting() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        for (index, version) in ["1.0", "1.1", "1.2"].enumerated() {
            let at = base.addingTimeInterval(TimeInterval(index) * 24 * 3600)
            XCTAssertTrue(makeCoordinator(version: version, now: { at })
                .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
        }

        // 400 days later the window has rolled past all three.
        let later = base.addingTimeInterval(400 * 24 * 3600)
        XCTAssertTrue(makeCoordinator(version: "2.0", now: { later })
            .evaluateAndRecord(.cashConfirmed, moment: safeMoment))
    }

    // MARK: - The error quiet period

    func testPromptRefusedWithinTenSecondsOfAnErrorBanner() {
        var current = Date(timeIntervalSince1970: 1_700_000_000)
        let coordinator = makeCoordinator(now: { current })

        coordinator.noteErrorBanner()
        current = current.addingTimeInterval(5)
        XCTAssertFalse(coordinator.evaluateAndRecord(.cashConfirmed, moment: safeMoment))

        current = current.addingTimeInterval(6)
        XCTAssertTrue(coordinator.evaluateAndRecord(.cashConfirmed, moment: safeMoment))
    }

    // MARK: - Surface guards

    func testPromptRefusedDuringOnboarding() {
        let coordinator = makeCoordinator()
        let onboarding = ReviewPromptCoordinator.Moment(
            isSafeSurface: false,
            isSheetPresented: false
        )
        XCTAssertFalse(coordinator.evaluateAndRecord(.agreementSigned, moment: onboarding))
        XCTAssertEqual(coordinator.promptRequestCount, 0)
    }

    func testPromptRefusedOverAPresentedSheet() {
        let coordinator = makeCoordinator()
        let sheetUp = ReviewPromptCoordinator.Moment(
            isSafeSurface: true,
            isSheetPresented: true
        )
        XCTAssertFalse(coordinator.evaluateAndRecord(.expenseReviewCompleted, moment: sheetUp))
    }

    func testMissingMomentProviderFailsClosed() {
        // No provider installed (nothing on screen is knowable) → never prompt.
        XCTAssertFalse(makeCoordinator().evaluateAndRecord(.cashConfirmed))
    }

    // MARK: - A refused ask burns nothing

    func testRefusedEvaluationDoesNotConsumeTheVersion() {
        let coordinator = makeCoordinator()
        let sheetUp = ReviewPromptCoordinator.Moment(
            isSafeSurface: true,
            isSheetPresented: true
        )

        XCTAssertFalse(coordinator.evaluateAndRecord(.cashConfirmed, moment: sheetUp))
        XCTAssertNil(defaults.string(forKey: AppPreferenceKey.reviewPromptLastVersion))
        XCTAssertTrue(coordinator.evaluateAndRecord(.cashConfirmed, moment: safeMoment))
    }
}

/// Where a push lands and what it is allowed to show.
///
/// Every server push carries a scope (`BuildScopePushMessageAction.php:58-63`
/// writes one unconditionally), so the scope-less arms of the three handlers
/// never see a receipt event — which is what left `.receiptsUpdated` without a
/// live poster and sent a "Confirm?" tap to a thread with no confirm control.
@MainActor
final class PushNotificationRoutingTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var blockedSnapshot: Set<Int> = []

    override func setUp() {
        super.setUp()
        suiteName = "PushNotificationRoutingTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        blockedSnapshot = BlockedContentMasking.Registry.snapshot
    }

    override func tearDown() {
        BlockedContentMasking.Registry.replace(with: blockedSnapshot)
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeManager() -> PushNotificationManager {
        PushNotificationManager(defaults: defaults)
    }

    /// The shape the server actually sends: a `data` envelope that always names
    /// a scope, whatever the event is about.
    private func scopedPush(
        type: String,
        actorId: Int? = nil,
        at: String = "2026-08-13T09:00:00Z"
    ) -> [AnyHashable: Any] {
        var data: [String: Any] = [
            "type": type,
            "scope_type": "PAIR",
            "scope_id": 7,
            "entity_type": "payment",
            "at": at
        ]
        if let actorId {
            data["actor_id"] = actorId
        }
        return ["aps": ["alert": ["title": "Qarz-Qurs"]], "data": data]
    }

    // MARK: - A blocked person's push

    /// The push body is built from the actor's name and the title they typed,
    /// which is precisely what the block dialog promises to hide.
    func testForegroundPushFromABlockedActorIsNotPresented() {
        BlockedContentMasking.Registry.replace(with: [4242])
        let refreshed = XCTNSNotificationExpectation(name: .realtimeScopeUpdated)

        let options = makeManager().handleForegroundNotification(
            userInfo: scopedPush(type: "manual_reminder", actorId: 4242)
        )

        XCTAssertTrue(options.isEmpty)
        // Withheld from the screen, never from the refresh.
        wait(for: [refreshed], timeout: 1)
    }

    func testForegroundPushFromAnUnblockedActorStillBanners() {
        BlockedContentMasking.Registry.replace(with: [4242])

        let options = makeManager().handleForegroundNotification(
            userInfo: scopedPush(type: "manual_reminder", actorId: 99)
        )

        XCTAssertTrue(options.contains(.banner))
    }

    // MARK: - Where a receipt tap lands

    func testReceiptPushTapOpensActivityRatherThanTheThreadItNames() {
        let manager = makeManager()
        var openedRoutes: [PushNotificationRoute] = []
        var openedDestinations: [ActivityPushDestination] = []
        manager.setOpenedNotificationHandler { openedRoutes.append($0) }
        manager.setOpenedActivityHandler { openedDestinations.append($0) }

        manager.handleOpenedNotification(userInfo: scopedPush(type: "receipt_recorded"))

        // Confirm/dispute exists only in `ActivityReceiptsSection`.
        XCTAssertTrue(openedRoutes.isEmpty)
        XCTAssertEqual(openedDestinations.map(\.eventType), ["receipt_recorded"])
        XCTAssertEqual(openedDestinations.first?.kind, .receipt)
    }

    func testMoneyPushTapStillOpensTheThreadItNames() {
        let manager = makeManager()
        var openedRoutes: [PushNotificationRoute] = []
        var openedDestinations: [ActivityPushDestination] = []
        manager.setOpenedNotificationHandler { openedRoutes.append($0) }
        manager.setOpenedActivityHandler { openedDestinations.append($0) }

        manager.handleOpenedNotification(userInfo: scopedPush(type: "debt_created"))

        XCTAssertEqual(openedRoutes.map(\.context), [.pair(7)])
        XCTAssertTrue(openedDestinations.isEmpty)
    }

    // MARK: - The receipts inbox refresh

    func testForegroundReceiptPushRefreshesTheReceiptsInbox() {
        let refreshed = XCTNSNotificationExpectation(name: .receiptsUpdated)
        refreshed.handler = { notification in
            (notification.object as? ActivityPushDestination)?.eventType == "receipt_recorded"
        }

        _ = makeManager().handleForegroundNotification(
            userInfo: scopedPush(type: "receipt_recorded")
        )

        wait(for: [refreshed], timeout: 1)
    }

    func testBackgroundReceiptPushRefreshesTheReceiptsInbox() {
        let refreshed = XCTNSNotificationExpectation(name: .receiptsUpdated)

        let result = makeManager().handleBackgroundNotification(
            userInfo: scopedPush(type: "receipt_finalized")
        )

        XCTAssertEqual(result, .newData)
        wait(for: [refreshed], timeout: 1)
    }

    func testNonReceiptPushDoesNotTouchTheReceiptsInbox() {
        let refreshed = XCTNSNotificationExpectation(name: .receiptsUpdated)
        refreshed.isInverted = true

        _ = makeManager().handleForegroundNotification(
            userInfo: scopedPush(type: "debt_created")
        )

        wait(for: [refreshed], timeout: 0.2)
    }

    // MARK: - The notebook's own reminders

    /// The local reminder is deliberately shaped like a scope-less push: the
    /// scoped resolve declines it, the Activity one claims it. (The dictionary
    /// is restated here because `rescheduleAll` builds it against a real
    /// `UNUserNotificationCenter`, which a unit test has no authorized copy of.)
    func testLocalDueReminderTapOpensActivity() {
        let manager = makeManager()
        var openedRoutes: [PushNotificationRoute] = []
        var openedDestinations: [ActivityPushDestination] = []
        manager.setOpenedNotificationHandler { openedRoutes.append($0) }
        manager.setOpenedActivityHandler { openedDestinations.append($0) }

        let userInfo: [AnyHashable: Any] = [
            "type": "due_today",
            "ledger_entry_id": 31,
            "payload": ["obligation_id": 31]
        ]
        XCTAssertNil(ScopeContextResolver.resolvePushRoute(fromUserInfo: userInfo))

        manager.handleOpenedNotification(userInfo: userInfo)

        XCTAssertTrue(openedRoutes.isEmpty)
        XCTAssertEqual(openedDestinations.first?.kind, .reminder)
        // Two reminders in the same 09:00 batch must not read as one echo.
        XCTAssertEqual(openedDestinations.first?.entityKey, "31")
    }
}

/// The 1:1 thread's money depends on this observer alone — no view re-fetches
/// behind it — so the debounce window must not be a place events go missing.
@MainActor
final class RealtimeScopeObserverCoalescingTests: XCTestCase {
    private final class EventRecorder {
        var entityTypes: [String] = []
    }

    private var observer: RealtimeScopeObserver?

    override func tearDown() {
        observer = nil
        super.tearDown()
    }

    private func pairEvent(_ entityType: String) -> ScopeUpdatedEvent {
        ScopeUpdatedEvent(
            type: "scope.updated",
            scopeType: .pair,
            scopeId: 7,
            entityType: entityType
        )
    }

    /// A message landing inside a payment's window used to cancel it outright,
    /// and a message plan refreshes no money at all — so the new balance stayed
    /// off screen until the user pulled to refresh.
    func testDifferentEntitiesInsideOneWindowAreBothDelivered() async {
        let center = NotificationCenter()
        let recorder = EventRecorder()
        let delivered = expectation(description: "both events delivered")
        observer = RealtimeScopeObserver(
            scopeType: .pair,
            scopeId: 7,
            debounceNanoseconds: 30_000_000,
            notificationCenter: center
        ) { event in
            recorder.entityTypes.append(event.entityType ?? "")
            if recorder.entityTypes.count == 2 {
                delivered.fulfill()
            }
        }

        center.post(name: .realtimeScopeUpdated, object: pairEvent("payment"))
        center.post(name: .realtimeScopeUpdated, object: pairEvent("message"))

        await fulfillment(of: [delivered], timeout: 2)
        XCTAssertEqual(recorder.entityTypes, ["payment", "message"])
    }

    /// The burst collapse the debounce exists for is untouched.
    func testRepeatedEventsOfOneEntityStillCollapse() async {
        let center = NotificationCenter()
        let recorder = EventRecorder()
        let delivered = expectation(description: "one refresh")
        observer = RealtimeScopeObserver(
            scopeType: .pair,
            scopeId: 7,
            debounceNanoseconds: 30_000_000,
            notificationCenter: center
        ) { event in
            recorder.entityTypes.append(event.entityType ?? "")
            delivered.fulfill()
        }

        for _ in 0..<3 {
            center.post(name: .realtimeScopeUpdated, object: pairEvent("debt"))
        }

        await fulfillment(of: [delivered], timeout: 2)
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(recorder.entityTypes, ["debt"])
    }
}

/// §4's notebook reminders: the one unprompted thing the app says.
@MainActor
final class LedgerReminderContentTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func bodies(for direction: LedgerDirection?) -> [String] {
        LedgerReminderScheduler.reminders(
            for: [
                PersonalLedgerEntry(
                    id: 1,
                    counterpartyName: "Karim",
                    direction: direction,
                    amountMinor: 500_000,
                    dueDate: "2026-08-20"
                )
            ],
            now: DateParser.parse("2026-08-12T10:00:00Z")!,
            calendar: calendar
        ).map(\.body)
    }

    /// The notebook holds both directions, so a reminder that names only a
    /// person and a sum does not say whether to pay or to collect.
    func testReminderBodySaysWhichWayTheMoneyRuns() {
        let owed = bodies(for: .theyOweMe)
        let owing = bodies(for: .iOweThem)
        let undecoded = bodies(for: nil)

        XCTAssertEqual(owed.count, 2)
        XCTAssertNotEqual(owed, owing)
        // A row whose direction did not decode keeps the neutral wording.
        XCTAssertNotEqual(owed, undecoded)
        XCTAssertNotEqual(owing, undecoded)
    }

    /// Both local reminders are delivered under a type the scope-less resolver
    /// already claims, which is what puts the tap on Activity.
    func testReminderEventTypesAreRoutableActivityTypes() {
        let reminders = LedgerReminderScheduler.reminders(
            for: [
                PersonalLedgerEntry(
                    id: 31,
                    counterpartyName: "Karim",
                    amountMinor: 500_000,
                    dueDate: "2026-08-20"
                )
            ],
            now: DateParser.parse("2026-08-12T10:00:00Z")!,
            calendar: calendar
        )

        XCTAssertEqual(reminders.map(\.eventType), ["due_today", "due_overdue"])
        for reminder in reminders {
            XCTAssertTrue(
                ActivityPushDestination.reminderEventTypes.contains(reminder.eventType)
            )
        }
    }
}
