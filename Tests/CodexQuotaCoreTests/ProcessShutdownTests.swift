import Foundation
import Testing
@testable import CodexQuotaRuntime

@Suite("App-server process shutdown")
struct ProcessShutdownTests {
    @Test("A process that ignores terminate is force-stopped within the deadline")
    func forceStopsUncooperativeProcess() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "trap '' TERM; while :; do :; done"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        Thread.sleep(forTimeInterval: 0.05)

        let startedAt = Date()
        ProcessShutdown.stop(process, gracePeriod: 0.05, forcePeriod: 0.25)

        #expect(!process.isRunning)
        #expect(Date().timeIntervalSince(startedAt) < 1)
    }
}
