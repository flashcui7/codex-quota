import Foundation

public enum QuotaReadError: Error, Equatable, Sendable {
    case codexNotInstalled
    case launchFailed
    case timedOut
    case connectionClosed
    case malformedResponse
    case remoteFailure
    case responseTooLarge

    public var failureCategory: RefreshFailureCategory {
        switch self {
        case .codexNotInstalled:
            .codexNotInstalled
        case .timedOut:
            .timedOut
        case .launchFailed, .connectionClosed, .malformedResponse, .remoteFailure,
             .responseTooLarge:
            .unavailable
        }
    }
}

public protocol QuotaReading: Sendable {
    func readRateLimits() async throws -> GetAccountRateLimitsResponse
}

public enum RefreshIntent: Sendable {
    case automatic
    case manual
}

public struct RefreshResult: Equatable, Sendable {
    public let snapshot: QuotaSnapshot?
    public let failure: RefreshFailure?

    public init(snapshot: QuotaSnapshot?, failure: RefreshFailure?) {
        self.snapshot = snapshot
        self.failure = failure
    }
}

public actor RefreshCoordinator {
    private let reader: any QuotaReading
    private let store: any SnapshotPersisting
    private var inFlight: Task<RefreshResult, Never>?

    public init(reader: any QuotaReading, store: any SnapshotPersisting) {
        self.reader = reader
        self.store = store
    }

    public func refresh(intent: RefreshIntent) async -> RefreshResult {
        if let inFlight {
            return await inFlight.value
        }

        let reader = self.reader
        let store = self.store
        let task = Task<RefreshResult, Never> {
            do {
                let response = try await reader.readRateLimits()
                let snapshot = QuotaProjection.project(response, capturedAt: Date())
                try await store.saveState(QuotaStoreState(snapshot: snapshot, failure: nil))
                return RefreshResult(snapshot: snapshot, failure: nil)
            } catch {
                let category = (error as? QuotaReadError)?.failureCategory ?? .unavailable
                let failure = RefreshFailure(category: category, recordedAt: Date())
                let cached = try? await store.loadState().snapshot
                try? await store.saveState(QuotaStoreState(snapshot: cached, failure: failure))
                return RefreshResult(snapshot: cached, failure: failure)
            }
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }
}
