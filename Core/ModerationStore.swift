import Foundation
import Combine

/// Who the viewer has blocked, and the two commands that change that.
///
/// Split out of `AppState` because it owns state two very different callers need:
/// the UI, which is main-actor and wants `@Published`, and the model decoders,
/// which are neither. This class serves the first; it mirrors every change into
/// `BlockedContentMasking.Registry`, which serves the second.
///
/// That split is not optional. Masking runs inside `Decodable` initialisers, off
/// the main actor, so it cannot read a `@MainActor` property — and it has to run
/// there, because the alternative is masking at the ~100 places a user-authored
/// string reaches a `Text` (`MoneyChatPresentationSupport.itemPresentation` is
/// only one of them, and is itself `nonisolated`).
///
/// The set is persisted per user. Handoff §13.8.1 lists four surfaces where the
/// server still returns a blocked user's text unmasked, so the client is doing
/// real masking work rather than decorating a server decision; if that work only
/// began once `GET /me/blocks` came back, every relaunch would render one frame
/// of exactly the content the user blocked.
@MainActor
final class ModerationStore: ObservableObject {
    static let shared = ModerationStore()

    /// The masking source of truth. Written optimistically on block so
    /// suppression is instant — Apple's wording for this precaution is that a
    /// block "should remove it from the user's feed **instantly**", not after a
    /// refetch.
    @Published private(set) var blockedUserIds: Set<Int> = []
    /// The rows behind the Profile → Blocked users screen. Only populated by a
    /// real fetch; `blockedUserIds` can be non-empty while this is empty (a
    /// relaunch before the first refresh), which is why masking reads the set
    /// and never this.
    @Published private(set) var blocks: [UserBlock] = []
    @Published private(set) var isLoadingBlocks = false
    @Published private(set) var blocksErrorMessage: String?

    /// The report picker. Server-owned (handoff §13.7) with a compile-time
    /// fallback, because a Report button that opens an empty sheet is the same
    /// failure as no Report button at all.
    @Published private(set) var reportReasons: ReportReasonsPayload = .offlineFallback
    @Published private(set) var hasLoadedReportReasons = false

    private let apiClient: APIClient
    private let defaults: UserDefaults
    private static let blockedIdsKeyPrefix = "moderation_blocked_user_ids_v1_"
    private var currentUserId: Int?

    init(apiClient: APIClient = .shared, defaults: UserDefaults = .standard) {
        self.apiClient = apiClient
        self.defaults = defaults
    }

    // MARK: - Session lifecycle

    /// Binds the store to a signed-in user and restores their persisted set.
    ///
    /// Called with the id rather than reading a global so a session change can
    /// never leave one account masking against another account's blocks —
    /// swapping users mid-process is what the id comparison below guards.
    func activate(userId: Int) {
        guard currentUserId != userId else { return }
        currentUserId = userId
        blocks = []
        blocksErrorMessage = nil
        hasLoadedReportReasons = false
        reportReasons = .offlineFallback
        // Through `applyBlockedIds`, NOT by assigning `blockedUserIds`. Every
        // mask reads `BlockedContentMasking.Registry`, and only this method
        // mirrors into it — a direct write here left the registry empty for the
        // whole of launch, so the persisted set restored a value nothing
        // consulted and the first frame rendered exactly the text it was
        // supposed to hide.
        applyBlockedIds(restoredBlockedIds(for: userId))
    }

    /// Clears everything on sign-out. The persisted set is deliberately left on
    /// disk: it is keyed by user id, and the same person signing back in should
    /// not see a blocked counterparty's text again while the first fetch runs.
    func reset() {
        // Nil FIRST, so `applyBlockedIds` skips the persist and the departing
        // account's set survives on disk for their next sign-in — while the
        // in-memory registry is still cleared, which is the part that must not
        // outlive the session. Clearing the registry is not optional: it is
        // process-wide, so a stale set would have the next account masking
        // against the previous account's blocked ids.
        currentUserId = nil
        applyBlockedIds([])
        blocks = []
        blocksErrorMessage = nil
        isLoadingBlocks = false
        hasLoadedReportReasons = false
        reportReasons = .offlineFallback
    }

    // MARK: - Reads

    func isBlocked(_ userId: Int?) -> Bool {
        guard let userId else { return false }
        return blockedUserIds.contains(userId)
    }

    /// `GET /me/blocks`. Behind the MyID gate like every other authenticated
    /// feature, so callers must not fire it on a phone-only session — a 403
    /// here is not a state worth rendering.
    func refreshBlocks() async {
        guard let requestUserId = currentUserId, !isLoadingBlocks else { return }
        isLoadingBlocks = true
        blocksErrorMessage = nil
        defer { isLoadingBlocks = false }

        do {
            let response: BlockListResponse = try await apiClient.request(.blocks)
            // A sign-out or an account switch while this was in flight makes the
            // answer someone else's. Applying it would write one account's
            // blocked ids into another's registry AND persist them under the new
            // id — the exact cross-account bleed `activate` guards against.
            guard currentUserId == requestUserId else { return }
            blocks = response.data
            applyBlockedIds(Set(response.data.map(\.userId)))
        } catch {
            // The persisted set stays exactly as it was. A failed refresh must
            // never un-hide anything.
            blocksErrorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    func loadReportReasonsIfNeeded() async {
        guard !hasLoadedReportReasons else { return }
        do {
            let response: APIResponse<ReportReasonsPayload> = try await apiClient.request(.reportReasons)
            reportReasons = response.data.reasons.isEmpty ? .offlineFallback : response.data
            hasLoadedReportReasons = true
        } catch {
            // Keep the fallback picker and let the user file the report anyway.
            // The server revalidates `reason` regardless.
        }
    }

    // MARK: - Commands

    /// Blocks a user, hiding their words immediately and telling the server after.
    ///
    /// The optimistic order is deliberate and is the whole point of the local
    /// set: the tap that hides a slur must hide it on this frame. A refusal
    /// rolls the id back out, so the two can never disagree for longer than the
    /// round trip.
    @discardableResult
    func block(userId: Int, reason: String? = nil) async -> ModerationOutcome {
        let wasBlocked = blockedUserIds.contains(userId)
        applyBlockedIds(blockedUserIds.union([userId]))

        var body: [String: Any] = ["user_id": userId]
        if let reason, !reason.isEmpty { body["reason"] = reason }

        do {
            let response: APIResponse<UserBlock> = try await apiClient.request(
                .createBlock,
                method: "POST",
                body: body
            )
            // Refreshed rather than appended: `POST` is idempotent server-side,
            // so a second block must not produce a second row in the list.
            await refreshBlocks()
            return .blocked(response.data)
        } catch {
            if !wasBlocked {
                applyBlockedIds(blockedUserIds.subtracting([userId]))
            }
            return .failed(ErrorMessageResolver.readableMessage(for: error))
        }
    }

    /// Unblocks a user.
    ///
    /// Not optimistic, unlike `block`. Removing the id before the server agrees
    /// would put a blocked user's text back on screen on the strength of a
    /// request that may still fail — the asymmetry is intentional, since the two
    /// errors are not equally bad.
    @discardableResult
    func unblock(userId: Int) async -> ModerationOutcome {
        do {
            try await apiClient.requestVoid(.deleteBlock(userId: userId), method: "DELETE")
            applyBlockedIds(blockedUserIds.subtracting([userId]))
            blocks.removeAll { $0.userId == userId }
            return .unblocked
        } catch {
            // `404 moderation.block_not_found` means the row is already gone;
            // the local set is the thing that is stale, so converge on the
            // server rather than reporting an error the user cannot act on.
            if ErrorMessageResolver.serverCode(for: error) == "moderation.block_not_found" {
                applyBlockedIds(blockedUserIds.subtracting([userId]))
                blocks.removeAll { $0.userId == userId }
                return .unblocked
            }
            return .failed(ErrorMessageResolver.readableMessage(for: error))
        }
    }

    /// `POST /reports`. `details` is required when the reason is `other`, which
    /// the sheet enforces from `details_required_for` rather than from a literal.
    func submitReport(
        reportableType: ReportableType,
        reportableId: Int,
        reason: String,
        details: String?,
        context: ReportContext
    ) async -> ReportSubmissionOutcome {
        var body: [String: Any] = [
            "reportable_type": reportableType.rawValue,
            "reportable_id": reportableId,
            "reason": reason,
            "context": context.rawValue
        ]
        let trimmedDetails = details?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedDetails, !trimmedDetails.isEmpty {
            body["details"] = String(trimmedDetails.prefix(ModerationFieldLimits.reportDetails))
        }

        do {
            let response: APIResponse<ContentReportReceipt> = try await apiClient.request(
                .reports,
                method: "POST",
                body: body
            )
            return .submitted(response.data)
        } catch {
            // "You already reported this" is a success from the user's point of
            // view — the item is in the queue. Showing it as an error invites a
            // second, pointless submission (handoff §13.7).
            if ErrorMessageResolver.serverCode(for: error) == "moderation.report_already_submitted" {
                return .alreadyReported
            }
            // `throttle:moderation-reports` is 10/hour per user. That limiter
            // used to drop `Retry-After`, which is why clients assumed 60
            // seconds; it now sends both the header and `retry_after`, so the
            // countdown is read rather than guessed (handoff §0.0 ask 3).
            // Only a 429 gets a countdown. `retry_after` is meaningless on a 422
            // or a 403, and attaching it there would put "try again in 0:00" on a
            // refusal that retrying can never clear.
            let isThrottled = ErrorMessageResolver.serverCode(for: error) == "moderation.report_rate_limited"
            return .failed(
                ErrorMessageResolver.readableMessage(for: error),
                retryAfter: isThrottled ? AuthRetryAdvice.seconds(from: error) : nil
            )
        }
    }

    // MARK: - Persistence

    private func applyBlockedIds(_ ids: Set<Int>) {
        blockedUserIds = ids
        // Mirrored into the thread-safe registry FIRST: model decoders read it
        // off the main actor, and a response already in flight must not decode
        // against the previous set.
        BlockedContentMasking.Registry.replace(with: ids)
        guard let currentUserId else { return }
        defaults.set(Array(ids).sorted(), forKey: Self.blockedIdsKey(for: currentUserId))
    }

    private func restoredBlockedIds(for userId: Int) -> Set<Int> {
        let stored = defaults.array(forKey: Self.blockedIdsKey(for: userId)) as? [Int] ?? []
        return Set(stored)
    }

    private static func blockedIdsKey(for userId: Int) -> String {
        "\(blockedIdsKeyPrefix)\(userId)"
    }
}

/// `GET /me/blocks` answers `{ "data": [...], "total": n }` — the `GET /contacts`
/// shape, not the length-aware paginator (`ListUserBlocksController.php`).
private struct BlockListResponse: Decodable {
    let data: [UserBlock]
    let total: Int?
}

enum ModerationOutcome {
    case blocked(UserBlock)
    case unblocked
    case failed(String)
}

enum ReportSubmissionOutcome {
    case submitted(ContentReportReceipt)
    /// `409 moderation.report_already_submitted`.
    case alreadyReported
    case failed(String, retryAfter: TimeInterval?)
}

enum ModerationFieldLimits {
    /// `StoreContentReportController.php` validates `details` as `max:2000`.
    static let reportDetails = 2000
    /// `reason` on a block is `max:64` — it is a short tag, not a note.
    static let blockReason = 64
}
