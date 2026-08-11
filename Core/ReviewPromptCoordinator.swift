import Foundation
import StoreKit
import SwiftUI
import UIKit

/// Decides *eligibility* for the App Store rating prompt; iOS decides whether a
/// dialog actually appears. Every guard lives here, in one place, so the three
/// trigger sites stay one-liners and the rules cannot drift apart.
///
/// A prompt is asked for only on the success branch of a **completed loop** —
/// cash confirmed as received, an agreement signed, an expense review committed
/// — and never:
///   - within 10 seconds of any error banner this session,
///   - twice for the same marketing version,
///   - more than 3 times in any rolling 365 days (mirrors the OS cap, so the
///     app never *tries* more often than iOS would allow),
///   - during onboarding or while a lock/legal/identity surface owns the window,
///   - while any sheet or full-screen cover is presented.
///
/// A failed evaluation records nothing: the version is not burned and the next
/// completed loop gets a fresh chance.
@MainActor
final class ReviewPromptCoordinator: ObservableObject {
    enum Trigger: String {
        case cashConfirmed = "cash_confirmed"
        case agreementSigned = "agreement_signed"
        case expenseReviewCompleted = "expense_review_completed"
    }

    /// What the host knows about this exact instant. Produced by the provider
    /// the root view installs; tests hand one in directly.
    struct Moment {
        /// Main tabs up, onboarding done, and none of launch overlay / app lock /
        /// legal re-acceptance / identity sheet owns the window.
        var isSafeSurface: Bool
        var isSheetPresented: Bool
    }

    static let shared = ReviewPromptCoordinator()

    /// Increments once per *eligible* request; the root host observes it and
    /// calls SwiftUI's `requestReview`.
    @Published private(set) var promptRequestCount = 0

    static let errorQuietInterval: TimeInterval = 10
    static let yearWindow: TimeInterval = 365 * 24 * 60 * 60
    static let maxPromptsPerYear = 3
    /// The wait between a completed loop and the eligibility check, long enough
    /// for the flow's own sheet to finish dismissing — a prompt raised over a
    /// dismissing sheet is silently dropped by UIKit.
    static let evaluationDelay: Duration = .seconds(2)

    private let defaults: UserDefaults
    private let appVersion: String
    private let now: () -> Date
    private var momentProvider: (() -> Moment)?
    private var lastErrorBannerAt: Date?
    private var isEvaluationScheduled = false

    init(
        defaults: UserDefaults = .standard,
        appVersion: String = APIClientHeaders.appVersionValue ?? "unknown",
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.appVersion = appVersion
        self.now = now
    }

    /// Installed once by the root view; captures live references (`AppState`,
    /// the lock manager), so the answer is current at evaluation time, not at
    /// install time.
    func installMomentProvider(_ provider: @escaping () -> Moment) {
        momentProvider = provider
    }

    /// Called from the one shared error surface (`AppErrorBanner`). Asking for
    /// five stars seconds after showing a failure is worse than not asking.
    func noteErrorBanner() {
        lastErrorBannerAt = now()
    }

    /// The three trigger sites call this on their success branch. Evaluation is
    /// deferred so the flow's sheet can come down first; overlapping triggers
    /// collapse into one evaluation.
    func noteCompletedLoop(_ trigger: Trigger) {
        guard !isEvaluationScheduled else { return }
        isEvaluationScheduled = true
        Task { [weak self] in
            try? await Task.sleep(for: Self.evaluationDelay)
            guard let self else { return }
            self.isEvaluationScheduled = false
            self.evaluateAndRecord(trigger)
        }
    }

    /// All guards, in order; records the prompt only when every one passes.
    /// Exposed (with an injectable `moment`) so the guard logic is unit-testable
    /// without UIKit windows or timers.
    @discardableResult
    func evaluateAndRecord(_ trigger: Trigger, moment: Moment? = nil) -> Bool {
        let moment = moment
            ?? momentProvider?()
            ?? Moment(isSafeSurface: false, isSheetPresented: true)
        guard moment.isSafeSurface, !moment.isSheetPresented else { return false }

        if let lastErrorBannerAt,
           now().timeIntervalSince(lastErrorBannerAt) < Self.errorQuietInterval {
            return false
        }

        guard defaults.string(forKey: AppPreferenceKey.reviewPromptLastVersion) != appVersion else {
            return false
        }

        let reference = now()
        let recentPrompts = promptDates().filter {
            reference.timeIntervalSince($0) < Self.yearWindow
        }
        guard recentPrompts.count < Self.maxPromptsPerYear else { return false }

        defaults.set(appVersion, forKey: AppPreferenceKey.reviewPromptLastVersion)
        defaults.set(
            (recentPrompts + [reference]).map(\.timeIntervalSince1970),
            forKey: AppPreferenceKey.reviewPromptDates
        )
        promptRequestCount += 1
        Analytics.track("review_prompt_requested", properties: ["trigger": trigger.rawValue])
        return true
    }

    private func promptDates() -> [Date] {
        let raw = defaults.array(forKey: AppPreferenceKey.reviewPromptDates) as? [Double] ?? []
        return raw.map(Date.init(timeIntervalSince1970:))
    }

    /// Whether anything is modally presented over the key window. SwiftUI keeps
    /// no global sheet registry, so the honest answer comes from UIKit — the
    /// same walk `AuthVerifyOTPView` uses to host the MyID SDK.
    static func isAnySheetPresented() -> Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController?
            .presentedViewController != nil
    }
}

/// Mounts the actual `requestReview` call at the root. The coordinator only
/// ever *asks*; this is the one place the ask reaches StoreKit.
struct ReviewPromptHostModifier: ViewModifier {
    @ObservedObject private var coordinator = ReviewPromptCoordinator.shared
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content
            .onChange(of: coordinator.promptRequestCount) { count in
                guard count > 0 else { return }
                requestReview()
            }
    }
}

extension View {
    func reviewPromptHost() -> some View {
        modifier(ReviewPromptHostModifier())
    }
}
