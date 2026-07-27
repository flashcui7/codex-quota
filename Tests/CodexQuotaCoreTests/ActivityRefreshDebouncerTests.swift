import Testing
@testable import CodexQuotaCore

@Suite("Activity refresh debouncer")
struct ActivityRefreshDebouncerTests {
    @Test("A burst of activity triggers one refresh")
    func coalescesBurst() async throws {
        let counter = DebounceCounter()
        let debouncer = ActivityRefreshDebouncer(delay: .milliseconds(40)) {
            await counter.increment()
        }

        await debouncer.signal()
        try await Task.sleep(for: .milliseconds(10))
        await debouncer.signal()
        try await Task.sleep(for: .milliseconds(70))

        #expect(await counter.value == 1)
        await debouncer.cancel()
    }

    @Test("Separated bursts trigger separate refreshes")
    func preservesSeparatedBursts() async throws {
        let counter = DebounceCounter()
        let debouncer = ActivityRefreshDebouncer(delay: .milliseconds(30)) {
            await counter.increment()
        }

        await debouncer.signal()
        try await Task.sleep(for: .milliseconds(50))
        await debouncer.signal()
        try await Task.sleep(for: .milliseconds(50))

        #expect(await counter.value == 2)
        await debouncer.cancel()
    }

    @Test("Cancellation prevents a pending refresh")
    func cancelsPendingRefresh() async throws {
        let counter = DebounceCounter()
        let debouncer = ActivityRefreshDebouncer(delay: .milliseconds(40)) {
            await counter.increment()
        }

        await debouncer.signal()
        await debouncer.cancel()
        try await Task.sleep(for: .milliseconds(60))

        #expect(await counter.value == 0)
    }

    @Test("A newer cancellation rejects stale activity but allows wake activity")
    func generationRejectsReorderedStaleSignal() async {
        let counter = DebounceCounter()
        let debouncer = ActivityRefreshDebouncer(delay: .milliseconds(20)) {
            await counter.increment()
        }

        await debouncer.cancel(through: 1)
        await debouncer.signal(generation: 0)
        try? await Task.sleep(for: .milliseconds(40))
        #expect(await counter.value == 0)

        await debouncer.signal(generation: 2)
        let refreshed = await debounceEventually {
            await counter.value == 1
        }
        #expect(refreshed)
        await debouncer.cancel()
    }
}

private actor DebounceCounter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}

private func debounceEventually(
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
