import Foundation

public enum CodexQuotaRefreshTiming {
    public static let activityDebounce: Duration = .seconds(3)
    public static let fallbackInterval: Duration = .seconds(300)
}

public actor RefreshScheduler {
    private let interval: Duration
    private var loop: Task<Void, Never>?
    public private(set) var nextRefreshAt: Date?

    public init(interval: Duration) {
        self.interval = interval
    }

    public func start(operation: @escaping @Sendable () async -> Void) {
        guard loop == nil else { return }
        let interval = self.interval
        loop = Task { [weak self] in
            await self?.runLoop(interval: interval, operation: operation)
        }
    }

    public func cancel() {
        loop?.cancel()
        loop = nil
        nextRefreshAt = nil
    }

    private func runLoop(
        interval: Duration,
        operation: @escaping @Sendable () async -> Void
    ) async {
        while !Task.isCancelled {
            let nextRefreshAt = Date().addingTimeInterval(
                durationTimeInterval(interval)
            )
            self.nextRefreshAt = nextRefreshAt
            await operation()
            guard !Task.isCancelled else { return }
            do {
                let remaining = nextRefreshAt.timeIntervalSinceNow
                if remaining > 0 {
                    try await Task.sleep(for: .seconds(remaining))
                }
            } catch {
                return
            }
        }
    }
}

func durationTimeInterval(_ duration: Duration) -> TimeInterval {
    let components = duration.components
    return TimeInterval(components.seconds)
        + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
}
