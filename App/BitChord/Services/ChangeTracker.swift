import Combine
import Foundation
import Observation

/// Re-runs `apply` whenever what `read` observes changes, for wiring one `@Observable` object's
/// state into another (settings into the engine, the queue into the engine's look-ahead).
///
/// `withObservationTracking` fires once per registration; this re-arms after every change and
/// drops repeated values, so `apply` runs only for real changes. Changes are applied on the next
/// main-actor turn, coalescing a burst of writes (a preset writing seven bands) into one call.
@MainActor
final class ChangeTracker {
    private var cancelled = false
    private var cancellables: Set<AnyCancellable> = []

    /// Starts tracking. `apply` runs once now with the current value unless `initial` is false.
    @discardableResult
    static func track<Value: Equatable>(
        _ read: @escaping @MainActor () -> Value,
        initial: Bool = true,
        apply: @escaping @MainActor (Value) -> Void
    ) -> ChangeTracker {
        let tracker = ChangeTracker()
        let first = read()
        if initial { apply(first) }
        tracker.arm(read: read, last: first, apply: apply)
        return tracker
    }

    func cancel() {
        cancelled = true
        cancellables.forEach { $0.cancel() }
        cancellables.removeAll()
    }

    /// Tracks a Combine observable (used by the iOS 15-compatible settings model).
    @discardableResult
    static func track<Owner: ObservableObject, Value: Equatable>(
        observing owner: Owner,
        _ read: @escaping @MainActor () -> Value,
        initial: Bool = true,
        apply: @escaping @MainActor (Value) -> Void
    ) -> ChangeTracker {
        let tracker = ChangeTracker()
        var last = read()
        if initial { apply(last) }
        let cancellable = owner.objectWillChange.sink { [weak tracker] _ in
            Task { @MainActor [weak tracker] in
                guard let tracker, !tracker.cancelled else { return }
                let now = read()
                if now != last {
                    last = now
                    apply(now)
                }
            }
        }
        tracker.cancellables.insert(cancellable)
        return tracker
    }

    private func arm<Value: Equatable>(read: @escaping @MainActor () -> Value, last: Value, apply: @escaping @MainActor (Value) -> Void) {
        guard !cancelled else { return }
        withObservationTracking {
            _ = read()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.cancelled else { return }
                let now = read()
                if now != last { apply(now) }
                self.arm(read: read, last: now, apply: apply)
            }
        }
    }
}
