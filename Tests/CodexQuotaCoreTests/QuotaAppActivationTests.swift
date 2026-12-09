import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Quota app activation")
struct QuotaAppActivationTests {
    @Test("A notification or manual open can inspect without Codex")
    func userLaunchWithoutCodex() {
        let state = QuotaAppActivation(backgroundLaunch: false, codexRunning: false, suppressed: false)
        #expect(state.mode == .inspection)
        #expect(!state.showsMenuBar)
        #expect(state.shouldExitAfterWindowCloses)
    }

    @Test("Background following never starts without Codex or through suppression")
    func backgroundLaunch() {
        #expect(QuotaAppActivation(backgroundLaunch: true, codexRunning: false, suppressed: false).mode == .exit)
        #expect(QuotaAppActivation(backgroundLaunch: true, codexRunning: true, suppressed: true).mode == .exit)
        #expect(QuotaAppActivation(backgroundLaunch: true, codexRunning: true, suppressed: false).mode == .following)
    }

    @Test("Explicit notification inspection does not clear same-session suppression")
    func suppressedInspection() {
        var state = QuotaAppActivation(backgroundLaunch: false, codexRunning: true, suppressed: true)
        state.requestInspection()
        #expect(state.mode == .inspection)
        let promoted = state.codexDidLaunch()
        #expect(!promoted)
        #expect(state.mode == .inspection)
    }

    @Test("A new Codex session promotes inspection and owns suppression reset")
    func promotion() {
        var state = QuotaAppActivation(backgroundLaunch: false, codexRunning: false, suppressed: true)
        let promoted = state.codexDidLaunch()
        #expect(promoted)
        #expect(state.mode == .following)
        #expect(state.showsMenuBar)
        #expect(!state.shouldExitAfterWindowCloses)
        let promotedAgain = state.codexDidLaunch()
        #expect(!promotedAgain)
    }

    @Test("A notification can override an initial background-exit decision")
    func pendingNotification() {
        var state = QuotaAppActivation(backgroundLaunch: true, codexRunning: false, suppressed: false)
        state.requestInspection()
        #expect(state.mode == .inspection)
    }

    @Test("Only the last Codex exit ends the app")
    func finalExit() {
        var state = QuotaAppActivation(backgroundLaunch: false, codexRunning: true, suppressed: false)
        state.codexDidTerminate(lastInstance: false)
        #expect(state.mode == .following)
        state.codexDidTerminate(lastInstance: true)
        #expect(state.mode == .exit)
        #expect(!state.showsMenuBar)
    }
}
