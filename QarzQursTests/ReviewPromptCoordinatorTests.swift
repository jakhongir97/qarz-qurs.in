import XCTest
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
