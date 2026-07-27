import Testing
@testable import CodexQuotaCore

@Suite("Automatic refresh power state")
struct AutomaticRefreshPowerStateTests {
    @Test("Repeated sleep and wake notifications are idempotent")
    func deduplicatesPowerTransitions() {
        var state = AutomaticRefreshPowerState()

        #expect(!state.isSuspended)
        #expect(state.generation == 0)
        let firstSuspend = state.suspend()
        #expect(firstSuspend)
        #expect(state.isSuspended)
        #expect(state.generation == 1)
        #expect(!state.wakeRefreshPending)
        let secondSuspend = state.suspend()
        #expect(!secondSuspend)
        #expect(state.generation == 1)
        let firstResume = state.resume()
        #expect(firstResume)
        #expect(!state.isSuspended)
        #expect(state.generation == 2)
        #expect(state.wakeRefreshPending)
        let secondResume = state.resume()
        #expect(!secondResume)
        #expect(state.generation == 2)

        state.refreshDidStart()
        #expect(!state.wakeRefreshPending)
    }

    @Test("A later sleep clears an unfulfilled wake refresh")
    func sleepClearsWakePending() {
        var state = AutomaticRefreshPowerState()
        _ = state.suspend()
        _ = state.resume()
        #expect(state.wakeRefreshPending)

        _ = state.suspend()
        #expect(!state.wakeRefreshPending)
    }

    @Test("Wake during an in-flight refresh produces one follow-up read")
    func wakeRefreshSurvivesInFlightGuard() async throws {
        let harness = WakeRefreshHarness()
        let firstRead = Task {
            await harness.refresh(intent: .automatic)
        }
        let started = await eventually {
            await harness.readCount == 1
        }
        #expect(started)

        #expect(await harness.suspend())
        #expect(await harness.resume())
        #expect(!(await harness.resume()))
        await harness.refresh(intent: .automatic)
        await firstRead.value

        #expect(await harness.readCount == 2)
    }

    @Test("A manual read started after wake consumes the pending refresh")
    func manualReadConsumesWakePending() async {
        let harness = WakeRefreshHarness()

        #expect(await harness.suspend())
        #expect(await harness.resume())
        await harness.refresh(intent: .manual)

        #expect(await harness.readCount == 1)
    }
}

private enum WakeRefreshIntent {
    case automatic
    case manual
}

private actor WakeRefreshHarness {
    private var powerState = AutomaticRefreshPowerState()
    private var isRefreshing = false
    private(set) var readCount = 0

    func suspend() -> Bool {
        powerState.suspend()
    }

    func resume() -> Bool {
        powerState.resume()
    }

    func refresh(intent: WakeRefreshIntent) async {
        guard !powerState.isSuspended, !isRefreshing else { return }
        powerState.refreshDidStart()
        isRefreshing = true
        readCount += 1
        try? await Task.sleep(for: .milliseconds(60))
        isRefreshing = false
        if powerState.wakeRefreshPending {
            await refresh(intent: .automatic)
        }
    }
}

private func eventually(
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
