import AppKit
import CodexQuotaCore
import Darwin
import Foundation

public typealias QuotaReaderError = QuotaReadError

public enum CodexExecutableLocator {
    public static func installedURL() -> URL? {
        let applicationURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: "com.openai.codex"
        )
        return executableURL(in: [
            applicationURL,
            URL(fileURLWithPath: "/Applications/ChatGPT.app"),
            URL(fileURLWithPath: "/Applications/Codex.app"),
        ].compactMap { $0 })
    }

    static func executableURL(in applicationURLs: [URL]) -> URL? {
        let relativePaths = [
            "Contents/Resources/codex-cli/bin/codex",
            "Contents/Resources/codex",
        ]
        let fileManager = FileManager.default
        return applicationURLs.lazy.flatMap { applicationURL in
            relativePaths.map { applicationURL.appending(path: $0) }
        }.first { candidate in
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: candidate.path, isDirectory: &isDirectory)
                && !isDirectory.boolValue
                && fileManager.isExecutableFile(atPath: candidate.path)
        }
    }
}

public struct CodexAppServerReader: QuotaReading, Sendable {
    public let executableURL: URL
    public let initializeTimeout: TimeInterval
    public let requestTimeout: TimeInterval
    public let maxLineBytes: Int
    private let lifetime = AppServerLifetime()

    public init(
        executableURL: URL,
        initializeTimeout: TimeInterval = 8,
        requestTimeout: TimeInterval = 3,
        maxLineBytes: Int = JSONLineFramer.defaultMaxLineBytes
    ) {
        self.executableURL = executableURL
        self.initializeTimeout = initializeTimeout
        self.requestTimeout = requestTimeout
        self.maxLineBytes = maxLineBytes
    }

    public func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        try await Task.detached(priority: .utility) {
            try readBlocking()
        }.value
    }

    /// Permanently closes this reader when the owning app is terminating.
    public func cancel() {
        lifetime.cancel()
    }

    private func readBlocking() throws -> GetAccountRateLimitsResponse {
        let process = Process()
        let standardInput = Pipe()
        let standardOutput = Pipe()
        process.executableURL = executableURL
        process.arguments = ["app-server", "--stdio"]
        process.standardInput = standardInput
        process.standardOutput = standardOutput
        process.standardError = FileHandle.nullDevice

        do {
            try lifetime.launch(process)
        } catch let error as QuotaReadError {
            throw error
        } catch {
            throw QuotaReaderError.launchFailed
        }

        defer {
            try? standardInput.fileHandleForWriting.close()
            lifetime.finish(process)
            try? standardOutput.fileHandleForReading.close()
        }

        let inputDescriptor = standardInput.fileHandleForWriting.fileDescriptor
        guard fcntl(inputDescriptor, F_SETNOSIGPIPE, 1) >= 0 else {
            throw QuotaReaderError.connectionClosed
        }

        let descriptor = standardOutput.fileHandleForReading.fileDescriptor
        let flags = fcntl(descriptor, F_GETFL)
        guard flags >= 0, fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) >= 0 else {
            throw QuotaReaderError.connectionClosed
        }

        var framer = JSONLineFramer(maxLineBytes: maxLineBytes)

        try writeRequest(
            [
                "id": 1,
                "method": "initialize",
                "params": [
                    "clientInfo": [
                        "name": "codex-quota",
                        "title": "Codex 额度",
                        "version": "1.0",
                    ],
                    "capabilities": [String: Any](),
                ],
            ],
            to: standardInput.fileHandleForWriting
        )

        let initializeLine = try readResponseLine(
            expectedID: 1,
            descriptor: descriptor,
            process: process,
            timeout: initializeTimeout,
            framer: &framer
        )
        try validateInitializeResponse(initializeLine)

        try writeRequest(
            ["method": "initialized"],
            to: standardInput.fileHandleForWriting
        )

        try writeRequest(
            [
                "id": 2,
                "method": "account/rateLimits/read",
                "params": NSNull(),
            ],
            to: standardInput.fileHandleForWriting
        )

        let line = try readResponseLine(
            expectedID: 2,
            descriptor: descriptor,
            process: process,
            timeout: requestTimeout,
            framer: &framer
        )

        do {
            guard let response = try AppServerResponseDecoder(expectedID: 2).consume(line) else {
                throw QuotaReaderError.malformedResponse
            }
            return response
        } catch AppServerProtocolError.remoteFailure {
            throw QuotaReaderError.remoteFailure
        } catch {
            throw QuotaReaderError.malformedResponse
        }
    }

    private func validateInitializeResponse(_ line: String) throws {
        guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)),
              let dictionary = object as? [String: Any],
              dictionary["result"] is [String: Any]
        else {
            throw QuotaReaderError.malformedResponse
        }
    }

    private func writeRequest(_ object: [String: Any], to handle: FileHandle) throws {
        guard JSONSerialization.isValidJSONObject(object) else {
            throw QuotaReaderError.malformedResponse
        }
        var data: Data
        do {
            data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        } catch {
            throw QuotaReaderError.malformedResponse
        }
        data.append(0x0A)
        do {
            try handle.write(contentsOf: data)
        } catch {
            throw QuotaReaderError.connectionClosed
        }
    }

    private func readResponseLine(
        expectedID: Int,
        descriptor: Int32,
        process: Process,
        timeout: TimeInterval,
        framer: inout JSONLineFramer
    ) throws -> String {
        let deadline = Date().addingTimeInterval(timeout)
        var bytes = [UInt8](repeating: 0, count: 4_096)

        while Date() < deadline {
            let count = Darwin.read(descriptor, &bytes, bytes.count)
            if count > 0 {
                let data = Data(bytes.prefix(Int(count)))
                let lines: [Data]
                do {
                    lines = try framer.append(data)
                } catch JSONLineFramerError.responseTooLarge {
                    throw QuotaReaderError.responseTooLarge
                } catch {
                    throw QuotaReaderError.malformedResponse
                }
                for lineData in lines {
                    let line = String(decoding: lineData, as: UTF8.self)
                    guard let object = try? JSONSerialization.jsonObject(with: lineData),
                          let dictionary = object as? [String: Any]
                    else {
                        throw QuotaReaderError.malformedResponse
                    }
                    guard (dictionary["id"] as? Int) == expectedID else { continue }
                    if dictionary["error"] != nil {
                        throw QuotaReaderError.remoteFailure
                    }
                    return line
                }
            } else if count == 0 {
                throw QuotaReaderError.connectionClosed
            } else if errno != EAGAIN && errno != EWOULDBLOCK {
                throw QuotaReaderError.connectionClosed
            }

            if !process.isRunning {
                throw QuotaReaderError.connectionClosed
            }
            usleep(20_000)
        }
        throw QuotaReaderError.timedOut
    }
}

/// The lock also covers launch, so an already queued detached read cannot start after cancellation.
private final class AppServerLifetime: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var processes: [ObjectIdentifier: Process] = [:]

    func launch(_ process: Process) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !cancelled else { throw QuotaReadError.connectionClosed }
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
