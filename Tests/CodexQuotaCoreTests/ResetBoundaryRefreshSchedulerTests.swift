import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Reset-boundary refresh scheduler")
struct ResetBoundaryRefreshSchedulerTests {
    @Test("A reset before fallback refreshes exactly once")
    func refreshesOnceBeforeFallback() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()
        let snapshot = makeSnapshot(
            capturedAt: now,
            resetsAt: now.addingTimeInterval(0.02)
        )

        await scheduler.schedule(
            snapshot: snapshot,
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment()
        }
        let refreshed = await resetEventually {
            await counter.value == 1
        }
        #expect(refreshed)
        #expect(await counter.value == 1)

        await scheduler.schedule(
            snapshot: snapshot,
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment()
        }
        try await Task.sleep(for: .milliseconds(30))
        #expect(await counter.value == 1)
    }

    @Test("A reset at or after fallback is not scheduled")
    func ignoresResetAfterFallback() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: now,
                resetsAt: now.addingTimeInterval(0.2)
            ),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.1)
        ) {
            await counter.increment()
        }
        try await Task.sleep(for: .milliseconds(40))

        #expect(await counter.value == 0)
        #expect(await scheduler.scheduledBoundary == nil)
    }

    @Test("Minimum delay must not push the reset refresh past fallback")
    func ignoresEffectiveDateAfterFallback() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(50)
        )
        let now = Date()

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: now,
                resetsAt: now.addingTimeInterval(0.01)
            ),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.03)
        ) {
            await counter.increment()
        }
        try await Task.sleep(for: .milliseconds(80))

        #expect(await counter.value == 0)
        #expect(await scheduler.scheduledBoundary == nil)
    }

    @Test("A snapshot captured after the boundary needs no extra read")
    func ignoresAlreadyReadBoundary() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()
        let reset = now.addingTimeInterval(-0.1)

        await scheduler.schedule(
            snapshot: makeSnapshot(capturedAt: now, resetsAt: reset),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment()
        }
        try await Task.sleep(for: .milliseconds(30))

        #expect(await counter.value == 0)
        #expect(await scheduler.scheduledBoundary == nil)
    }

    @Test("A read after reset is sufficient even during the grace period")
    func ignoresBoundaryReadDuringDefaultGracePeriod() async {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler()
        let boundary = Date()
        let capturedAt = boundary.addingTimeInterval(10)

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: capturedAt,
                resetsAt: boundary
            ),
            now: capturedAt,
            nextFallbackAt: capturedAt.addingTimeInterval(100)
        ) {
            await counter.increment()
        }

        #expect(await scheduler.scheduledBoundary == nil)
        #expect(await counter.value == 0)
    }

    @Test("A newer valid boundary replaces the pending task")
    func replacesPendingBoundary() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()
        let first = now.addingTimeInterval(0.08)
        let second = now.addingTimeInterval(0.02)

        await scheduler.schedule(
            snapshot: makeSnapshot(capturedAt: now, resetsAt: first),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment(boundary: first)
        }
        await scheduler.schedule(
            snapshot: makeSnapshot(capturedAt: now, resetsAt: second),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment(boundary: second)
        }
        let refreshed = await resetEventually {
            await counter.value == 1
        }
        #expect(refreshed)

        #expect(await counter.value == 1)
        #expect(await counter.boundaries == [second])
    }

    @Test("Cancellation prevents a pending reset refresh")
    func cancellationStopsPendingRefresh() async throws {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: now,
                resetsAt: now.addingTimeInterval(0.03)
            ),
            now: now,
            nextFallbackAt: now.addingTimeInterval(0.2)
        ) {
            await counter.increment()
        }
        await scheduler.cancel()
        try await Task.sleep(for: .milliseconds(50))

        #expect(await counter.value == 0)
        #expect(await scheduler.scheduledBoundary == nil)
    }

    @Test("An earlier Spark reset cannot schedule ahead of the visible Codex reset")
    func ignoresSparkResetBeforeVisibleCodex() async {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()
        let sparkReset = now.addingTimeInterval(10)
        let codexReset = now.addingTimeInterval(20)

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: now,
                items: [
                    makeItem(id: "codex_spark.primary", name: "Spark", resetsAt: sparkReset),
                    makeItem(id: "codex.primary", name: "Codex", resetsAt: codexReset),
                ]
            ),
            now: now,
            nextFallbackAt: now.addingTimeInterval(15)
        ) {
            await counter.increment()
        }

        #expect(await scheduler.scheduledBoundary == nil)
        #expect(await counter.value == 0)
        await scheduler.cancel()
    }

    @Test("The visible Codex reset still schedules when Spark resets earlier")
    func schedulesVisibleCodexReset() async {
        let counter = ResetCounter()
        let scheduler = ResetBoundaryRefreshScheduler(
            gracePeriod: 0,
            minimumDelay: .milliseconds(5)
        )
        let now = Date()
        let sparkReset = now.addingTimeInterval(10)
        let codexReset = now.addingTimeInterval(20)

        await scheduler.schedule(
            snapshot: makeSnapshot(
                capturedAt: now,
                items: [
                    makeItem(id: "codex_spark.primary", name: "Spark", resetsAt: sparkReset),
                    makeItem(id: "codex.primary", name: "Codex", resetsAt: codexReset),
                ]
            ),
            now: now,
            nextFallbackAt: now.addingTimeInterval(30)
        ) {
            await counter.increment()
        }

        #expect(await scheduler.scheduledBoundary == codexReset)
        #expect(await counter.value == 0)
        await scheduler.cancel()
    }
}

private actor ResetCounter {
    private(set) var value = 0
    private(set) var boundaries: [Date] = []

    func increment() {
        value += 1
    }

    func increment(boundary: Date) {
        value += 1
        boundaries.append(boundary)
    }
}

private func makeSnapshot(capturedAt: Date, resetsAt: Date) -> QuotaSnapshot {
    makeSnapshot(capturedAt: capturedAt, items: [makeItem(resetsAt: resetsAt)])
}

private func makeSnapshot(capturedAt: Date, items: [QuotaItem]) -> QuotaSnapshot {
    QuotaSnapshot(
        schemaVersion: 1,
        capturedAt: capturedAt,
        items: items,
        resetCredits: ResetCreditSummary(
            availableCount: 0,
            earliestExpiry: nil
        )
    )
}

private func makeItem(
    id: String = "codex.primary",
    name: String = "Codex",
    resetsAt: Date
) -> QuotaItem {
    QuotaItem(
        id: id,
        shortName: name,
        remainingPercent: 50,
        windowDurationMinutes: 300,
        resetsAt: resetsAt,
        limitID: name == "Codex" ? "codex" : "codex_spark",
        slot: "primary"
    )
}

private func resetEventually(
    attempts: Int = 50,
    condition: @escaping @Sendable () async -> Bool
) async -> Bool {
    for _ in 0..<attempts {
        if await condition() {
            return true
        }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}
