import Foundation

public actor ResetBoundaryRefreshScheduler {
    private let gracePeriod: TimeInterval
    private let minimumDelay: Duration
    private var pending: Task<Void, Never>?
    private var attemptedBoundaries: Set<Date> = []
    public private(set) var scheduledBoundary: Date?

    public init(
        gracePeriod: TimeInterval = 30,
        minimumDelay: Duration = .seconds(5)
    ) {
        self.gracePeriod = gracePeriod
        self.minimumDelay = minimumDelay
    }

    public func schedule(
        snapshot: QuotaSnapshot,
        now: Date = Date(),
        nextFallbackAt: Date,
        operation: @escaping @Sendable () async -> Void
    ) {
        schedule(
            boundaries: snapshot.menuItems.compactMap(\.resetsAt),
            capturedAt: snapshot.capturedAt,
            now: now,
            nextFallbackAt: nextFallbackAt,
            operation: operation
        )
    }

    public func schedule(
        boundaries: [Date],
        capturedAt: Date,
        now: Date = Date(),
        nextFallbackAt: Date,
        operation: @escaping @Sendable () async -> Void
    ) {
        guard let boundary = boundaries.min() else {
            cancel()
            return
        }

        let target = boundary.addingTimeInterval(gracePeriod)
        guard capturedAt < boundary,
              !attemptedBoundaries.contains(boundary)
        else {
            cancel()
            return
        }
        let delay = max(
            target.timeIntervalSince(now),
            durationTimeInterval(minimumDelay)
        )
        guard now.addingTimeInterval(delay) < nextFallbackAt else {
            cancel()
            return
        }
        guard scheduledBoundary != boundary else { return }

        cancel()
        scheduledBoundary = boundary
        pending = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            await self?.fire(boundary: boundary, operation: operation)
        }
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
        scheduledBoundary = nil
    }

    private func fire(
        boundary: Date,
        operation: @escaping @Sendable () async -> Void
    ) async {
        guard scheduledBoundary == boundary,
              !attemptedBoundaries.contains(boundary)
        else { return }
        pending = nil
        scheduledBoundary = nil
        attemptedBoundaries.insert(boundary)
        await operation()
    }
}
