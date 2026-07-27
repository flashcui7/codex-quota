import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Refresh coordination")
struct RefreshCoordinatorTests {
    @Test("Oversized protocol output is an unavailable refresh")
    func responseTooLargeIsUnavailable() {
        #expect(QuotaReadError.responseTooLarge.failureCategory == .unavailable)
    }

    @Test("Bounded read failures keep the last successful snapshot")
    func boundedReadFailuresKeepLastSuccess() async {
        for error in [QuotaReadError.timedOut, .responseTooLarge] {
            let store = MemorySnapshotStore(snapshot: FixtureSnapshot.codex45)
            let reader = ScriptedReader(result: .failure(error))
            let coordinator = RefreshCoordinator(reader: reader, store: store)

            let result = await coordinator.refresh(intent: .automatic)

            #expect(result.snapshot == FixtureSnapshot.codex45)
            #expect(await store.snapshot == FixtureSnapshot.codex45)
        }
    }

    @Test("Failed refresh keeps the last successful snapshot")
    func failedRefreshKeepsLastSuccess() async {
        let store = MemorySnapshotStore(snapshot: FixtureSnapshot.codex45)
        let reader = ScriptedReader(result: .failure(QuotaReadError.connectionClosed))
        let coordinator = RefreshCoordinator(reader: reader, store: store)

        let result = await coordinator.refresh(intent: .automatic)

        #expect(result.snapshot == FixtureSnapshot.codex45)
        #expect(await store.snapshot == FixtureSnapshot.codex45)
        #expect(await store.failure?.category == .unavailable)
    }

    @Test("Concurrent refreshes share one live read")
    func concurrentRefreshesShareOneRead() async {
        let store = MemorySnapshotStore()
        let reader = CountingReader(response: FixtureResponse.codex90, delay: .milliseconds(50))
        let coordinator = RefreshCoordinator(reader: reader, store: store)

        async let first = coordinator.refresh(intent: .automatic)
        async let second = coordinator.refresh(intent: .manual)
        _ = await (first, second)

        #expect(await reader.readCount == 1)
    }
}

private actor MemorySnapshotStore: SnapshotPersisting {
    var state: QuotaStoreState

    var snapshot: QuotaSnapshot? { state.snapshot }
    var failure: RefreshFailure? { state.failure }

    init(snapshot: QuotaSnapshot? = nil) {
        state = QuotaStoreState(snapshot: snapshot, failure: nil)
    }

    func loadState() async throws -> QuotaStoreState { state }
    func saveState(_ state: QuotaStoreState) async throws { self.state = state }
}

private actor ScriptedReader: QuotaReading {
    let result: Result<GetAccountRateLimitsResponse, Error>

    init(result: Result<GetAccountRateLimitsResponse, Error>) {
        self.result = result
    }

    func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        try result.get()
    }
}

private actor CountingReader: QuotaReading {
    private(set) var readCount = 0
    let response: GetAccountRateLimitsResponse
    let delay: Duration

    init(response: GetAccountRateLimitsResponse, delay: Duration) {
        self.response = response
        self.delay = delay
    }

    func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        readCount += 1
        try? await Task.sleep(for: delay)
        return response
    }
}

private enum FixtureResponse {
    static let codex90: GetAccountRateLimitsResponse = {
        let limit = RateLimitSnapshot(
            limitId: "codex",
            limitName: nil,
            primary: RateLimitWindow(
                usedPercent: 10,
                windowDurationMins: 10_080,
                resetsAt: 1_785_323_236
            ),
            secondary: nil
        )
        return GetAccountRateLimitsResponse(
            rateLimits: limit,
            rateLimitsByLimitId: ["codex": limit],
            rateLimitResetCredits: nil
        )
    }()
}
