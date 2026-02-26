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
