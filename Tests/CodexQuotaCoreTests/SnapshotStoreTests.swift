import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Snapshot persistence")
struct SnapshotStoreTests {
    @Test("Round-trips one atomic sanitized state generation")
    func roundTripsState() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let store = FileSnapshotStore(directoryURL: directory)
        let snapshot = FixtureSnapshot.codex45
        let failure = RefreshFailure(category: .timedOut, recordedAt: .distantPast)

        try await store.saveState(QuotaStoreState(snapshot: snapshot, failure: failure))

        #expect(try await store.loadState() == QuotaStoreState(snapshot: snapshot, failure: failure))
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files == [FileSnapshotStore.stateFilename])
        let bytes = try Data(contentsOf: directory.appending(path: FileSnapshotStore.stateFilename))
        let text = String(decoding: bytes, as: UTF8.self)
        #expect(!text.contains("accessToken"))
        #expect(!text.contains("accountId"))
    }

    @Test("Rejects a snapshot from an unsupported schema")
    func rejectsUnsupportedSchema() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let store = FileSnapshotStore(directoryURL: directory)
        let unsupported = QuotaSnapshot(
            schemaVersion: 99,
            capturedAt: .distantPast,
            items: [],
            resetCredits: .init(availableCount: 0, earliestExpiry: nil)
        )
        try await store.saveState(QuotaStoreState(snapshot: unsupported, failure: nil))

        await #expect(throws: SnapshotStoreError.unsupportedSchema) {
            _ = try await store.loadState()
        }
    }
}

enum FixtureSnapshot {
    static let codex45 = QuotaSnapshot(
        schemaVersion: 1,
        capturedAt: Date(timeIntervalSince1970: 1_784_724_400),
        items: [
            QuotaItem(
                id: "codex.primary",
                shortName: "Codex",
                remainingPercent: 45,
                windowDurationMinutes: 10_080,
                resetsAt: Date(timeIntervalSince1970: 1_785_323_236),
                limitID: "codex",
                slot: "primary"
            ),
        ],
        resetCredits: .init(availableCount: 2, earliestExpiry: nil)
    )
}
