import Foundation
import Combine

@MainActor
final class RealtimeScopeObserver {
    private let scopeType: ScopeType
    private let scopeId: Int
    private let debounceNanoseconds: UInt64
    private let notificationCenter: NotificationCenter

    private var onEvent: @MainActor (ScopeUpdatedEvent) async -> Void
    private var scopeUpdatedCancellable: AnyCancellable?
    private var debounceTask: Task<Void, Never>?
    private var pendingEvents: [ScopeUpdatedEvent] = []

    init(
        scopeType: ScopeType,
        scopeId: Int,
        debounceNanoseconds: UInt64,
        notificationCenter: NotificationCenter = .default,
        onEvent: @escaping @MainActor (ScopeUpdatedEvent) async -> Void
    ) {
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.debounceNanoseconds = debounceNanoseconds
        self.notificationCenter = notificationCenter
        self.onEvent = onEvent
        observeScopeUpdates()
    }

    func updateHandler(_ onEvent: @escaping @MainActor (ScopeUpdatedEvent) async -> Void) {
        self.onEvent = onEvent
    }

    deinit {
        debounceTask?.cancel()
        scopeUpdatedCancellable?.cancel()
    }

    private func observeScopeUpdates() {
        scopeUpdatedCancellable = notificationCenter
            .publisher(for: .realtimeScopeUpdated)
            .compactMap { $0.object as? ScopeUpdatedEvent }
            .filter { [scopeType, scopeId] event in
                event.scopeType == scopeType && event.scopeId == scopeId
            }
            .sink { [weak self] event in
                self?.scheduleDebouncedEvent(event)
            }
    }

    /// Coalesces the window rather than replacing it. A burst of the same
    /// entity still collapses to one refresh, but two events of DIFFERENT
    /// entities inside the window are both delivered: cancelling used to drop
    /// the earlier one outright, and because `detailRefreshPlan` maps a message
    /// to `.partial([.messages])` — which `refreshRealtimeSegments` returns
    /// from without touching money — a word arriving 300 ms after a payment
    /// cancelled the money refresh and left the new balance off screen.
    private func scheduleDebouncedEvent(_ event: ScopeUpdatedEvent) {
        pendingEvents.append(event)
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await Task.sleep(nanoseconds: debounceNanoseconds)
            } catch {
                // Cancelled by a newer event: the queue is deliberately left
                // standing so its replacement drains this one too.
                return
            }
            if Task.isCancelled { return }
            var seenEntityTypes = Set<String>()
            let events = self.pendingEvents.filter {
                seenEntityTypes.insert($0.entityType ?? "").inserted
            }
            self.pendingEvents = []
            for event in events {
                await self.onEvent(event)
            }
        }
    }
}

@MainActor
final class RealtimeRefreshGate {
    private var isFetching = false
    private var hasQueuedRefresh = false

    func run(
        onStart: () -> Void,
        onFinish: () -> Void,
        operation: () async -> Void
    ) async {
        if isFetching {
            hasQueuedRefresh = true
            return
        }

        repeat {
            hasQueuedRefresh = false
            isFetching = true
            onStart()
            await operation()
            onFinish()
            isFetching = false
        } while hasQueuedRefresh
    }
}

enum RealtimeRefreshSegment: Hashable {
    case scopeSnapshot
    case expenses
    case debts
    case bundles
    case members
    case dueSummary
    /// The 1:1 thread's words (§9). Alone among the segments it moves no money,
    /// which is why it is a segment at all: it names the one refresh a message
    /// push needs so the rest of the plan can stay away from it.
    case messages
}

enum RealtimeDetailRefreshPlan: Equatable {
    case partial(Set<RealtimeRefreshSegment>)
    case fullReload
}

struct RealtimeListRefreshTarget: OptionSet, Hashable {
    let rawValue: Int

    static let pairs = RealtimeListRefreshTarget(rawValue: 1 << 0)
    static let groups = RealtimeListRefreshTarget(rawValue: 1 << 1)
    static let all: RealtimeListRefreshTarget = [.pairs, .groups]
}

@MainActor
enum RealtimeRefreshSupport {
    static func normalizedEntityType(_ rawEntityType: String?) -> String? {
        guard let rawEntityType else { return nil }
        let normalized = rawEntityType
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return normalized.isEmpty ? nil : normalized
    }

    static func containsAnyKeyword(_ normalizedEntityType: String, keywords: [String]) -> Bool {
        keywords.contains { normalizedEntityType.contains($0) }
    }

    /// A word in a 1:1 thread arrived. §0.0.22 renamed the push's `entity_type`
    /// from `pair_message` to `message`; both are accepted because an event
    /// broadcast before the rename still says the old thing.
    static func isPairMessageEntity(_ rawEntityType: String?) -> Bool {
        guard let normalized = normalizedEntityType(rawEntityType) else { return false }
        return containsAnyKeyword(normalized, keywords: ["message"])
    }

    static func detailRefreshPlan(
        for scopeType: ScopeType,
        rawEntityType: String?
    ) -> RealtimeDetailRefreshPlan {
        guard let normalized = normalizedEntityType(rawEntityType) else {
            return .fullReload
        }

        switch scopeType {
        case .pair:
            // FIRST, and it has to be first: the old spelling `pair_message`
            // contains "pair", so any order that tests the money keywords
            // before this one routes a message to `[.scopeSnapshot, .dueSummary]`
            // and reloads balances that did not move while the words that did
            // arrive stay off screen.
            if isPairMessageEntity(normalized) {
                return .partial([.messages])
            }
            if containsAnyKeyword(normalized, keywords: ["expense"]) {
                return .partial([.scopeSnapshot, .expenses, .dueSummary])
            }
            if containsAnyKeyword(normalized, keywords: ["debt"]) {
                return .partial([.scopeSnapshot, .debts, .dueSummary])
            }
            if containsAnyKeyword(
                normalized,
                keywords: ["payment", "pay", "obligation", "settlement", "pair"]
            ) {
                return .partial([.scopeSnapshot, .dueSummary])
            }
        case .group:
            if containsAnyKeyword(normalized, keywords: ["expense_bundle", "bundle"]) {
                return .partial([.scopeSnapshot, .bundles])
            }
            if containsAnyKeyword(normalized, keywords: ["expense"]) {
                return .partial([.scopeSnapshot, .expenses])
            }
            if containsAnyKeyword(normalized, keywords: ["debt"]) {
                return .partial([.scopeSnapshot, .debts])
            }
            if containsAnyKeyword(normalized, keywords: ["member", "user", "group"]) {
                return .partial([.scopeSnapshot, .members])
            }
        }

        return .fullReload
    }

    static func chatListRefreshTarget(for event: ScopeUpdatedEvent?) -> RealtimeListRefreshTarget {
        guard let scopeType = event?.scopeType else {
            return .all
        }

        switch scopeType {
        case .pair:
            return .pairs
        case .group:
            return .groups
        }
    }
}
