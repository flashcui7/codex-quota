import CodexQuotaCore
import Darwin
import Foundation

public enum AntigravityExecutableLocator {
    public static func installedURL(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        fileManager: FileManager = .default
    ) -> URL? {
        var candidates: [URL] = []

        if let overridePath = environment["ANTIGRAVITY_CLI_PATH"], !overridePath.isEmpty {
            candidates.append(URL(fileURLWithPath: overridePath))
        }

        candidates.append(homeDirectory.appending(path: ".local/bin/agy"))
        candidates.append(URL(fileURLWithPath: "/opt/homebrew/bin/agy"))
        candidates.append(URL(fileURLWithPath: "/usr/local/bin/agy"))

        if let pathEnv = environment["PATH"] {
            for component in pathEnv.split(separator: ":") where !component.isEmpty {
                candidates.append(
                    URL(fileURLWithPath: String(component), isDirectory: true)
                        .appending(path: "agy")
                )
            }
        }

        return executableURL(in: candidates, fileManager: fileManager)
    }

    static func executableURL(
        in candidates: [URL],
        fileManager: FileManager = .default
    ) -> URL? {
        var seen: Set<String> = []
        for candidate in candidates {
            let path = candidate.standardizedFileURL.path
            guard seen.insert(path).inserted else { continue }
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: path, isDirectory: &isDirectory),
               !isDirectory.boolValue,
               fileManager.isExecutableFile(atPath: path)
            {
                return candidate
            }
        }
        return nil
    }
}

public struct AntigravityUsageReader: AntigravityQuotaReading, Sendable {
    public static let defaultTimeout: TimeInterval = 12
    public static let defaultMaxOutputBytes = 1_048_576

    public let executableURL: URL
    public let timeout: TimeInterval
    public let maxOutputBytes: Int
    private let lifetime = AntigravityProcessLifetime()

    public init(
        executableURL: URL,
        timeout: TimeInterval = AntigravityUsageReader.defaultTimeout,
        maxOutputBytes: Int = AntigravityUsageReader.defaultMaxOutputBytes
    ) {
        self.executableURL = executableURL
        self.timeout = timeout
        self.maxOutputBytes = maxOutputBytes
    }

    public func readUsage() async throws -> AntigravityUsageResponse {
        try await Task.detached(priority: .utility) {
            try readBlocking()
        }.value
    }

    public func cancel() {
        lifetime.cancel()
    }

    private func readBlocking() throws -> AntigravityUsageResponse {
        let process = Process()
        let standardOutput = Pipe()
        let standardError = Pipe()

        process.executableURL = executableURL
        process.arguments = ["usage", "--json"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = standardOutput
        process.standardError = standardError

        var environment = ProcessInfo.processInfo.environment
        let homeBin = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".local/bin").path
        let existingPath = environment["PATH"] ?? "/usr/bin:/bin"
        if !existingPath.split(separator: ":").contains(Substring(homeBin)) {
            environment["PATH"] = "\(homeBin):/opt/homebrew/bin:/usr/local/bin:\(existingPath)"
        }
        process.environment = environment

        do {
            try lifetime.launch(process)
        } catch let error as AntigravityReadError {
            throw error
        } catch {
            throw AntigravityReadError.launchFailed
        }

        defer {
            lifetime.finish(process)
            try? standardOutput.fileHandleForReading.close()
            try? standardError.fileHandleForReading.close()
        }

        let stdoutFD = standardOutput.fileHandleForReading.fileDescriptor
        let stderrFD = standardError.fileHandleForReading.fileDescriptor
        guard Self.setNonBlocking(stdoutFD), Self.setNonBlocking(stderrFD) else {
            throw AntigravityReadError.connectionClosed
        }

        let deadline = Date().addingTimeInterval(timeout)
        var stdoutData = Data()
        var stderrData = Data()
        var stdoutEOF = false
        var stderrEOF = false
        var buffer = [UInt8](repeating: 0, count: 8_192)
        let maxStderrBytes = 65_536

        while Date() < deadline {
            if !stdoutEOF {
                let outcome = Self.drain(
                    descriptor: stdoutFD,
                    buffer: &buffer,
                    into: &stdoutData,
                    maxBytes: maxOutputBytes,
                    failOnOverflow: true
                )
                switch outcome {
                case .readMore: break
                case .eof: stdoutEOF = true
                case .overflow: throw AntigravityReadError.responseTooLarge
                case .failed: stdoutEOF = true
                }
            }

            if !stderrEOF {
                let outcome = Self.drain(
                    descriptor: stderrFD,
                    buffer: &buffer,
                    into: &stderrData,
                    maxBytes: maxStderrBytes,
                    failOnOverflow: false
                )
                if case .eof = outcome { stderrEOF = true }
                if case .failed = outcome { stderrEOF = true }
            }

            if stdoutEOF && stderrEOF && !process.isRunning {
                break
            }
            usleep(20_000)
        }

        if process.isRunning {
            throw AntigravityReadError.timedOut
        }

        // Final drain after exit in case bytes arrived right before termination.
        if !stdoutEOF {
            if case .overflow = Self.drain(
                descriptor: stdoutFD,
                buffer: &buffer,
                into: &stdoutData,
                maxBytes: maxOutputBytes,
                failOnOverflow: true
            ) {
                throw AntigravityReadError.responseTooLarge
            }
        }
        if !stderrEOF {
            _ = Self.drain(
                descriptor: stderrFD,
                buffer: &buffer,
                into: &stderrData,
                maxBytes: maxStderrBytes,
                failOnOverflow: false
            )
        }

        if process.terminationStatus != 0 {
            if Self.looksLikeAuthFailure(stdoutData: stdoutData, stderrData: stderrData) {
                throw AntigravityReadError.authenticationRequired
            }
            throw AntigravityReadError.remoteFailure
        }

        guard !stdoutData.isEmpty else {
            throw AntigravityReadError.malformedResponse
        }

        let decoded: AntigravityUsageResponse
        do {
            decoded = try JSONDecoder().decode(AntigravityUsageResponse.self, from: stdoutData)
        } catch {
            if Self.looksLikeAuthFailure(stdoutData: stdoutData, stderrData: stderrData) {
                throw AntigravityReadError.authenticationRequired
            }
            throw AntigravityReadError.malformedResponse
        }

        guard decoded.status.uppercased() == "SUCCESS" else {
            if Self.looksLikeAuthFailure(stdoutData: stdoutData, stderrData: stderrData) {
                throw AntigravityReadError.authenticationRequired
            }
            throw AntigravityReadError.remoteFailure
        }

        return decoded
    }

    private enum DrainOutcome {
        case readMore
        case eof
        case overflow
        case failed
    }

    private static func setNonBlocking(_ descriptor: Int32) -> Bool {
        let flags = fcntl(descriptor, F_GETFL)
        guard flags >= 0 else { return false }
        return fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) >= 0
    }

    private static func drain(
        descriptor: Int32,
        buffer: inout [UInt8],
        into storage: inout Data,
        maxBytes: Int,
        failOnOverflow: Bool
    ) -> DrainOutcome {
        while true {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count > 0 {
                let incoming = Int(count)
                if storage.count + incoming > maxBytes {
                    if failOnOverflow {
                        return .overflow
                    }
                    let remaining = max(0, maxBytes - storage.count)
                    if remaining > 0 {
                        storage.append(contentsOf: buffer.prefix(remaining))
                    }
                } else {
                    storage.append(contentsOf: buffer.prefix(incoming))
                }
            } else if count == 0 {
                return .eof
            } else if errno == EAGAIN || errno == EWOULDBLOCK {
                return .readMore
            } else {
                return .failed
            }
        }
    }

    private static func looksLikeAuthFailure(stdoutData: Data, stderrData: Data) -> Bool {
        let combined = (
            String(decoding: stderrData, as: UTF8.self) + " "
                + String(decoding: stdoutData, as: UTF8.self)
        ).lowercased()
        let markers = [
            "authentication required",
            "not authenticated",
            "unauthenticated",
            "sign in",
            "please log in",
            "login required",
        ]
        return markers.contains { combined.contains($0) }
    }
}

private final class AntigravityProcessLifetime: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var processes: [ObjectIdentifier: Process] = [:]

    func launch(_ process: Process) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !cancelled else { throw AntigravityReadError.connectionClosed }
        try process.run()
        processes[ObjectIdentifier(process)] = process
    }

    func finish(_ process: Process) {
        lock.lock()
        defer { lock.unlock() }
        guard processes.removeValue(forKey: ObjectIdentifier(process)) != nil else { return }
        ProcessShutdown.stop(process)
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        cancelled = true
        for process in processes.values { ProcessShutdown.stop(process) }
        processes.removeAll()
    }
}
