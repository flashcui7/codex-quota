import Foundation
import Testing
@testable import CodexQuotaRuntime

@Suite("Bundled Codex executable discovery")
struct CodexExecutableLocatorTests {
    private static let currentPath = "Contents/Resources/codex-cli/bin/codex"
    private static let legacyPath = "Contents/Resources/codex"

    @Test("Finds current and legacy Desktop layouts", arguments: [currentPath, legacyPath])
    func supportsBothLayouts(relativePath: String) throws {
        let app = try TemporaryCodexApp()
        defer { app.remove() }
        let executable = try app.addFile(relativePath)

        #expect(CodexExecutableLocator.executableURL(in: [app.url]) == executable)
    }

    @Test("Prefers the current entrypoint when both layouts exist")
    func prefersCurrentLayout() throws {
        let app = try TemporaryCodexApp()
        defer { app.remove() }
        _ = try app.addFile(Self.legacyPath)
        let executable = try app.addFile(Self.currentPath)

        #expect(CodexExecutableLocator.executableURL(in: [app.url]) == executable)
    }

    @Test("Preserves the registered application's priority over fallback apps")
    func prefersRegisteredApplication() throws {
        let registered = try TemporaryCodexApp()
        defer { registered.remove() }
        let fallback = try TemporaryCodexApp()
        defer { fallback.remove() }
        let executable = try registered.addFile(Self.legacyPath)
        _ = try fallback.addFile(Self.currentPath)

        #expect(CodexExecutableLocator.executableURL(in: [registered.url, fallback.url]) == executable)
    }

    @Test("Skips missing applications and non-executable files")
    func skipsUnavailableCandidates() throws {
        let missing = try TemporaryCodexApp()
        defer { missing.remove() }
        let app = try TemporaryCodexApp()
        defer { app.remove() }
        _ = try app.addFile(Self.currentPath, executable: false)
        let executable = try app.addFile(Self.legacyPath)

        #expect(CodexExecutableLocator.executableURL(in: [missing.url, app.url]) == executable)
    }

    @Test("Returns nil for missing files and directories named codex")
    func rejectsMissingFilesAndDirectories() throws {
        let app = try TemporaryCodexApp()
        defer { app.remove() }
        #expect(CodexExecutableLocator.executableURL(in: [app.url]) == nil)
        try FileManager.default.createDirectory(
            at: app.url.appending(path: Self.currentPath),
            withIntermediateDirectories: true
        )

        #expect(CodexExecutableLocator.executableURL(in: [app.url]) == nil)
        #expect(CodexExecutableLocator.executableURL(in: []) == nil)
    }
}

private struct TemporaryCodexApp {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func addFile(_ relativePath: String, executable: Bool = true) throws -> URL {
        let file = url.appending(path: relativePath)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: file)
        try FileManager.default.setAttributes(
            [.posixPermissions: executable ? 0o755 : 0o644],
            ofItemAtPath: file.path
        )
        return file
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
