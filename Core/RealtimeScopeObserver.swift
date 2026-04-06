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

    private func scheduleDebouncedEvent(_ event: ScopeUpdatedEvent) {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await Task.sleep(nanoseconds: debounceNanoseconds)
            } catch {
                return
            }
            if Task.isCancelled { return }
            await onEvent(event)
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

    static func detailRefreshPlan(
        for scopeType: ScopeType,
        rawEntityType: String?
    ) -> RealtimeDetailRefreshPlan {
        guard let normalized = normalizedEntityType(rawEntityType) else {
            return .fullReload
        }

        switch scopeType {
        case .pair:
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
