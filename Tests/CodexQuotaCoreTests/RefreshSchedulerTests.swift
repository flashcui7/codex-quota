import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Persistent refresh scheduler")
struct RefreshSchedulerTests {
    @Test("Codex activity and fallback timing stay fixed")
    func codexQuotaTiming() {
        #expect(CodexQuotaRefreshTiming.activityDebounce == .seconds(3))
        #expect(CodexQuotaRefreshTiming.fallbackInterval == .seconds(300))
    }

    @Test("Starting twice creates one persistent refresh loop")
    func startsOnlyOnce() async throws {
        let counter = SchedulerCounter()
        let scheduler = RefreshScheduler(interval: .milliseconds(20))

        await scheduler.start { await counter.increment() }
        await scheduler.start { await counter.increment() }
        try await Task.sleep(for: .milliseconds(55))
        await scheduler.cancel()

        let count = await counter.value
        #expect(count >= 2)
        #expect(count <= 4)
        #expect(await scheduler.nextRefreshAt == nil)
    }

    @Test("Start refreshes immediately and cancellation stops the fallback")
    func startsImmediatelyAndCancelsPendingFallback() async throws {
        let counter = SchedulerCounter()
        let scheduler = RefreshScheduler(interval: .milliseconds(50))

        await scheduler.start { await counter.increment() }
        try await Task.sleep(for: .milliseconds(10))
        #expect(await counter.value == 1)

        await scheduler.cancel()
        try await Task.sleep(for: .milliseconds(70))
        #expect(await counter.value == 1)
        #expect(await scheduler.nextRefreshAt == nil)
    }

    @Test("The operation can observe the real next fallback date")
    func publishesNextFallbackBeforeRefreshing() async throws {
        let dates = SchedulerDateRecorder()
        let scheduler = RefreshScheduler(interval: .milliseconds(100))

        await scheduler.start {
            await dates.record(await scheduler.nextRefreshAt)
        }
        try await Task.sleep(for: .milliseconds(20))
        await scheduler.cancel()

        let observed = await dates.first
        #expect(observed != nil)
        #expect(observed!.timeIntervalSinceNow > 0.04)
        #expect(observed!.timeIntervalSinceNow < 0.2)
    }
}

private actor SchedulerCounter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}

private actor SchedulerDateRecorder {
    private(set) var first: Date?

    func record(_ date: Date?) {
        if first == nil {
            first = date
        }
    }
}
