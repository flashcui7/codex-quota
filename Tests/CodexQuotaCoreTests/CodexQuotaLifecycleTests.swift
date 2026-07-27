import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Codex quota lifecycle")
struct CodexQuotaLifecycleTests {
    @Test("Bootstrap launches quota only when Codex is running and not suppressed")
    func bootstrapPolicy() {
        #expect(
            CodexQuotaLifecyclePolicy.actions(
                for: .bootstrap(codexRunning: true, suppressed: false)
            ) == [.launchQuota]
        )
        #expect(
            CodexQuotaLifecyclePolicy.actions(
                for: .bootstrap(codexRunning: true, suppressed: true)
            ).isEmpty
        )
        #expect(
            CodexQuotaLifecyclePolicy.actions(
                for: .bootstrap(codexRunning: false, suppressed: true)
            ) == [.clearSuppression]
        )
    }

    @Test("A new Codex launch clears suppression and launches quota")
    func launchPolicy() {
        #expect(
            CodexQuotaLifecyclePolicy.actions(for: .codexLaunched)
                == [.clearSuppression, .launchQuota]
        )
    }

    @Test("Only the last Codex termination closes quota")
    func terminationPolicy() {
        #expect(
            CodexQuotaLifecyclePolicy.actions(
                for: .codexTerminated(lastInstance: false)
            ).isEmpty
        )
        #expect(
            CodexQuotaLifecyclePolicy.actions(
                for: .codexTerminated(lastInstance: true)
            ) == [.terminateQuota, .clearSuppression]
        )
    }

    @Test("Suppression marker round-trips and clear is idempotent")
    func suppressionStore() throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LifecycleSuppressionStore(directoryURL: root)

        #expect(store.isSuppressed == false)
        try store.markSuppressed()
        #expect(store.isSuppressed == true)
        try store.clear()
        try store.clear()
        #expect(store.isSuppressed == false)
    }
}
