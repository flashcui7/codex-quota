import Foundation

public enum SnapshotStoreError: Error, Equatable, Sendable {
    case unsupportedSchema
}

public enum RefreshFailureCategory: String, Codable, Equatable, Sendable {
    case codexNotInstalled
    case unavailable
    case timedOut
}

public struct RefreshFailure: Codable, Equatable, Sendable {
    public let category: RefreshFailureCategory
    public let recordedAt: Date

    public init(category: RefreshFailureCategory, recordedAt: Date) {
        self.category = category
        self.recordedAt = recordedAt
    }
}

public struct QuotaStoreState: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let snapshot: QuotaSnapshot?
    public let failure: RefreshFailure?

    public init(
        schemaVersion: Int = 1,
        snapshot: QuotaSnapshot?,
        failure: RefreshFailure?
    ) {
        self.schemaVersion = schemaVersion
        self.snapshot = snapshot
        self.failure = failure
    }

    public static let empty = QuotaStoreState(snapshot: nil, failure: nil)
}

public protocol SnapshotPersisting: Sendable {
    func loadState() async throws -> QuotaStoreState
    func saveState(_ state: QuotaStoreState) async throws
}

public actor FileSnapshotStore: SnapshotPersisting {
    public static let stateFilename = "quota-state-v1.json"

    private let directoryURL: URL
    private let fileManager: FileManager

    public init(directoryURL: URL, fileManager: FileManager = .default) {
        self.directoryURL = directoryURL
        self.fileManager = fileManager
    }

    public func loadState() async throws -> QuotaStoreState {
        try Self.readState(directoryURL: directoryURL, fileManager: fileManager)
    }

    public static func readState(
        directoryURL: URL,
        fileManager: FileManager = .default
    ) throws -> QuotaStoreState {
        let url = directoryURL.appending(path: Self.stateFilename)
        guard fileManager.fileExists(atPath: url.path) else { return .empty }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let state = try decoder.decode(QuotaStoreState.self, from: Data(contentsOf: url))
        guard state.schemaVersion == 1,
              state.snapshot == nil || state.snapshot?.schemaVersion == 1
        else {
            throw SnapshotStoreError.unsupportedSchema
        }
        return state
    }

    public func saveState(_ state: QuotaStoreState) async throws {
        try ensureDirectory()
        try encoder().encode(state).write(
            to: directoryURL.appending(path: Self.stateFilename),
            options: [.atomic]
        )
    }

    private func ensureDirectory() throws {
        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    private func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

}
