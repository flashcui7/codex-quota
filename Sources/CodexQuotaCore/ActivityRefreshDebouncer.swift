import Foundation

public actor ActivityRefreshDebouncer {
    private let delay: Duration
    private let operation: @Sendable () async -> Void
    private var pending: Task<Void, Never>?
    private var pendingGeneration: UInt64?
    private var cancelledThrough: UInt64?

    public init(
        delay: Duration,
        operation: @escaping @Sendable () async -> Void
    ) {
        self.delay = delay
        self.operation = operation
    }

    public func signal() {
        schedule(generation: nil)
    }

    public func signal(generation: UInt64) {
        if let cancelledThrough, generation <= cancelledThrough {
            return
        }
        schedule(generation: generation)
    }

    private func schedule(generation: UInt64?) {
        pending?.cancel()
        pendingGeneration = generation
        let delay = self.delay
        let operation = self.operation
        pending = Task {
            do {
                try await Task.sleep(for: delay)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            await operation()
        }
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
        pendingGeneration = nil
    }

    public func cancel(through generation: UInt64) {
        if let cancelledThrough {
            self.cancelledThrough = max(cancelledThrough, generation)
        } else {
            cancelledThrough = generation
        }
        if let pendingGeneration, pendingGeneration > generation {
            return
        }
        pending?.cancel()
        pending = nil
        pendingGeneration = nil
    }
}
