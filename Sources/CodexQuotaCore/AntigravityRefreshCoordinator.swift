import Foundation

public enum AntigravityReadError: Error, Equatable, Sendable {
    case cliNotInstalled
    case authenticationRequired
    case launchFailed
    case timedOut
    case connectionClosed
    case malformedResponse
    case remoteFailure
    case responseTooLarge

    public var failureCategory: AntigravityFailureCategory {
        switch self {
        case .cliNotInstalled:
            .cliNotInstalled
        case .authenticationRequired:
            .authenticationRequired
        case .timedOut:
            .timedOut
        case .launchFailed, .connectionClosed, .malformedResponse, .remoteFailure,
             .responseTooLarge:
            .unavailable
        }
    }
}

public protocol AntigravityQuotaReading: Sendable {
    func readUsage() async throws -> AntigravityUsageResponse
}

public struct AntigravityRefreshResult: Equatable, Sendable {
    public let snapshot: AntigravityQuotaSnapshot?
    public let failure: AntigravityRefreshFailure?

    public init(
        snapshot: AntigravityQuotaSnapshot?,
        failure: AntigravityRefreshFailure?
    ) {
        self.snapshot = snapshot
        self.failure = failure
    }
}

public actor AntigravityRefreshCoordinator {
    private let reader: any AntigravityQuotaReading
    private let store: any AntigravitySnapshotPersisting
    private var inFlight: Task<AntigravityRefreshResult, Never>?

    public init(
        reader: any AntigravityQuotaReading,
        store: any AntigravitySnapshotPersisting
    ) {
        self.reader = reader
        self.store = store
    }

    public func refresh(intent: RefreshIntent) async -> AntigravityRefreshResult {
        if let inFlight {
            return await inFlight.value
        }

        let reader = self.reader
        let store = self.store
        let task = Task<AntigravityRefreshResult, Never> {
            do {
                let response = try await reader.readUsage()
                let snapshot = AntigravityQuotaProjection.project(response, capturedAt: Date())
                try await store.saveState(AntigravityStoreState(snapshot: snapshot, failure: nil))
                return AntigravityRefreshResult(snapshot: snapshot, failure: nil)
            } catch {
                let category = (error as? AntigravityReadError)?.failureCategory ?? .unavailable
                let failure = AntigravityRefreshFailure(category: category, recordedAt: Date())
                let cached = try? await store.loadState().snapshot
                try? await store.saveState(AntigravityStoreState(snapshot: cached, failure: failure))
                return AntigravityRefreshResult(snapshot: cached, failure: failure)
            }
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }
}
