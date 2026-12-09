import Darwin
import Foundation
import Testing
@testable import CodexQuotaCore
@testable import CodexQuotaRuntime

@Suite("Codex app-server reader", .serialized)
struct CodexAppServerReaderTests {
    @Test("Uses the required handshake and shuts down the one-shot server")
    func performsStrictHandshake() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 10
        printf '%s\\n' "$initialize" >> \(FakeAppServer.logToken)
        printf '%s\\n' '{"id":1,"result":{}}'
        IFS= read -r initialized || exit 11
        printf '%s\\n' "$initialized" >> \(FakeAppServer.logToken)
        IFS= read -r request || exit 12
        printf '%s\\n' "$request" >> \(FakeAppServer.logToken)
        printf '%s\\n' '{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":null,"secondary":null},"rateLimitsByLimitId":{},"rateLimitResetCredits":{"availableCount":0,"credits":[]}}}'
        IFS= read -r keepalive
        """)
        defer { server.remove() }

        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 1
        )
        let response = try await reader.readRateLimits()

        #expect(response.rateLimits.limitId == "codex")
        let messages = try server.loggedMessages()
        #expect(messages.count == 3)
        #expect(messages[0]["method"] as? String == "initialize")
        #expect(messages[1]["method"] as? String == "initialized")
        #expect(messages[2]["method"] as? String == "account/rateLimits/read")
        let params = messages[0]["params"] as? [String: Any]
        let capabilities = params?["capabilities"] as? [String: Any]
        #expect(capabilities?["experimentalApi"] == nil)
        #expect(try server.waitUntilStopped())
    }

    @Test("Initialization has its own injectable timeout and reaps the server")
    func initializationTimeoutStopsServer() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 20
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 1
        )

        await #expect(throws: QuotaReadError.timedOut) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test("Rate-limit request has its own injectable timeout and reaps the server")
    func requestTimeoutStopsServer() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 30
        printf '%s\\n' '{"id":1,"result":{}}'
        IFS= read -r initialized || exit 31
        IFS= read -r request || exit 32
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 0.2
        )

        await #expect(throws: QuotaReadError.timedOut) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test("Oversized server output is sanitized and reaps the server")
    func oversizedOutputStopsServer() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 40
        printf '%s\\n' '{"padding":"xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"}'
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 1,
            maxLineBytes: 64
        )

        await #expect(throws: QuotaReadError.responseTooLarge) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test("Malformed server output is sanitized and reaps the server")
    func malformedOutputStopsServer() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 50
        printf '%s\\n' 'not-json'
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 1
        )

        await #expect(throws: QuotaReadError.malformedResponse) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test(
        "Initialization requires an object result and reaps the server",
        arguments: [
            #"{"id":1}"#,
            #"{"id":1,"result":null}"#,
        ]
    )
    func rejectsInvalidInitializeResult(responseLine: String) async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 60
        printf '%s\\n' '\(responseLine)'
        IFS= read -r initialized || exit 61
        IFS= read -r request || exit 62
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 0.2
        )

        await #expect(throws: QuotaReadError.malformedResponse) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test("A server that closes stdin becomes a controlled connection failure")
    func closedServerInputDoesNotRaiseSIGPIPE() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 70
        exec 0<&-
        printf '%s\\n' '{"id":1,"result":{}}'
        while :; do :; done
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(
            executableURL: server.executableURL,
            initializeTimeout: 1,
            requestTimeout: 1
        )

        await #expect(throws: QuotaReadError.connectionClosed) {
            _ = try await reader.readRateLimits()
        }
        #expect(try server.waitUntilStopped())
    }

    @Test("Production defaults keep phase and output bounds explicit")
    func productionDefaults() {
        let reader = CodexAppServerReader(executableURL: URL(fileURLWithPath: "/usr/bin/false"))

        #expect(reader.initializeTimeout == 8)
        #expect(reader.requestTimeout == 3)
        #expect(reader.maxLineBytes == 1_048_576)
    }

    @Test("App termination cancels an in-flight read and reaps its child")
    func cancellationStopsActiveServer() async throws {
        let server = try FakeAppServer(scriptBody: """
        IFS= read -r initialize || exit 80
        IFS= read -r keepalive
        """)
        defer { server.remove() }
        let reader = CodexAppServerReader(executableURL: server.executableURL)
        let task = Task { try await reader.readRateLimits() }
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: server.pidURL.path) {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(FileManager.default.fileExists(atPath: server.pidURL.path))
        let started = Date()
        reader.cancel()
        await #expect(throws: QuotaReadError.connectionClosed) { _ = try await task.value }
        #expect(Date().timeIntervalSince(started) < 2)
        #expect(try server.waitUntilStopped())
    }

    @Test("Cancellation prevents a detached read from launching later")
    func cancellationBeforeLaunch() async throws {
        let server = try FakeAppServer(scriptBody: "exit 0")
        defer { server.remove() }
        let reader = CodexAppServerReader(executableURL: server.executableURL)
        reader.cancel()
        await #expect(throws: QuotaReadError.connectionClosed) {
            _ = try await reader.readRateLimits()
        }
        #expect(!FileManager.default.fileExists(atPath: server.pidURL.path))
    }
}

private struct FakeAppServer {
    static let logToken = "__FAKE_LOG_PATH__"

    let directoryURL: URL
    let executableURL: URL
    let logURL: URL
    let pidURL: URL

    init(scriptBody: String) throws {
        let fileManager = FileManager.default
        directoryURL = fileManager.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        executableURL = directoryURL.appending(path: "fake-codex")
        logURL = directoryURL.appending(path: "messages.jsonl")
        pidURL = directoryURL.appending(path: "pid")
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let script = """
        #!/bin/sh
        printf '%s\\n' "$$" > \(Self.shellQuote(pidURL.path))
        \(scriptBody.replacingOccurrences(of: Self.logToken, with: Self.shellQuote(logURL.path)))
        """
        try Data(script.utf8).write(to: executableURL)
        try fileManager.setAttributes(
            [.posixPermissions: NSNumber(value: 0o755)],
            ofItemAtPath: executableURL.path
        )
    }

    func loggedMessages() throws -> [[String: Any]] {
        let data = try Data(contentsOf: logURL)
        return try data.split(separator: 0x0A).map { line in
            let object = try JSONSerialization.jsonObject(with: Data(line))
            guard let dictionary = object as? [String: Any] else {
                throw FakeAppServerError.invalidLog
            }
            return dictionary
        }
    }

    func waitUntilStopped() throws -> Bool {
        let text = try String(contentsOf: pidURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let pid = Int32(text) else {
            throw FakeAppServerError.invalidPID
        }

        for _ in 0..<100 {
            if Darwin.kill(pid, 0) != 0, errno == ESRCH {
                return true
            }
            usleep(10_000)
        }
        return false
    }

    func remove() {
        try? FileManager.default.removeItem(at: directoryURL)
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }
}

private enum FakeAppServerError: Error {
    case invalidLog
    case invalidPID
}
