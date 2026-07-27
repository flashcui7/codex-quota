import Foundation
import Testing
@testable import CodexQuotaRuntime

@Suite("Codex session activity monitor")
struct CodexSessionActivityMonitorTests {
    @Test("Directory changes emit activity and stop prevents later events")
    func emitsAndStops() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: root) }

        let counter = ActivityCounter()
        let monitor = CodexSessionActivityMonitor(directoryURL: root)
        await monitor.start {
            await counter.increment()
        }

        try Data("first".utf8).write(to: root.appending(path: "one.jsonl"))
        #expect(await waitForActivity(counter))

        try await Task.sleep(for: .milliseconds(250))
        await monitor.stop()
        let countAfterStop = await counter.value

        try Data("second".utf8).write(to: root.appending(path: "two.jsonl"))
        try await Task.sleep(for: .milliseconds(500))
        #expect(await counter.value == countAfterStop)
    }

    private func waitForActivity(_ counter: ActivityCounter) async -> Bool {
        for _ in 0..<30 {
            if await counter.value > 0 {
                return true
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }
}

private actor ActivityCounter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}
