import Darwin
import Foundation

enum ProcessShutdown {
    static func stop(
        _ process: Process,
        gracePeriod: TimeInterval = 0.25,
        forcePeriod: TimeInterval = 0.5
    ) {
        guard process.isRunning else {
            process.waitUntilExit()
            return
        }

        process.terminate()
        if waitForExit(process, timeout: gracePeriod) {
            process.waitUntilExit()
            return
        }

        _ = Darwin.kill(process.processIdentifier, SIGKILL)
        if waitForExit(process, timeout: forcePeriod) {
            process.waitUntilExit()
        }
    }

    private static func waitForExit(_ process: Process, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            usleep(10_000)
        }
        return !process.isRunning
    }
}
