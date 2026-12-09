import Foundation

public enum AntigravityFailureCategory: String, Codable, Equatable, Sendable {
    case cliNotInstalled
    case authenticationRequired
    case timedOut
    case unavailable
}

public struct AntigravityRefreshFailure: Codable, Equatable, Sendable {
    public let category: AntigravityFailureCategory
    public let recordedAt: Date

    public init(category: AntigravityFailureCategory, recordedAt: Date) {
        self.category = category
        self.recordedAt = recordedAt
    }
}

public struct AntigravityStoreState: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let snapshot: AntigravityQuotaSnapshot?
    public let failure: AntigravityRefreshFailure?

    public init(
        schemaVersion: Int = 1,
        snapshot: AntigravityQuotaSnapshot?,
        failure: AntigravityRefreshFailure?
    ) {
        self.schemaVersion = schemaVersion
        self.snapshot = snapshot
        self.failure = failure
    }

    public static let empty = AntigravityStoreState(snapshot: nil, failure: nil)
}

public protocol AntigravitySnapshotPersisting: Sendable {
    func loadState() async throws -> AntigravityStoreState
    func saveState(_ state: AntigravityStoreState) async throws
}

public actor FileAntigravitySnapshotStore: AntigravitySnapshotPersisting {
    public static let stateFilename = "antigravity-quota-state-v1.json"

    private let directoryURL: URL
    private let fileManager: FileManager

    public init(directoryURL: URL, fileManager: FileManager = .default) {
        self.directoryURL = directoryURL
        self.fileManager = fileManager
    }

    public func loadState() async throws -> AntigravityStoreState {
        try Self.readState(directoryURL: directoryURL, fileManager: fileManager)
    }

    public static func readState(
        directoryURL: URL,
        fileManager: FileManager = .default
    ) throws -> AntigravityStoreState {
        let url = directoryURL.appending(path: Self.stateFilename)
        guard fileManager.fileExists(atPath: url.path) else { return .empty }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let state = try decoder.decode(AntigravityStoreState.self, from: Data(contentsOf: url))
        guard state.schemaVersion == 1,
              state.snapshot == nil || state.snapshot?.schemaVersion == 1
        else {
            throw SnapshotStoreError.unsupportedSchema
        }
        return state
    }

    public func saveState(_ state: AntigravityStoreState) async throws {
        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(state).write(
            to: directoryURL.appending(path: Self.stateFilename),
            options: [.atomic]
        )
    }
}

public struct AntigravityPresentationState: Equatable, Sendable {
    public let availability: PresentationAvailability
    public let primaryPercent: Int?
    public let freshness: PresentationFreshness
    public let recoveryCategory: AntigravityFailureCategory?

    public init(
        availability: PresentationAvailability,
        primaryPercent: Int?,
        freshness: PresentationFreshness,
        recoveryCategory: AntigravityFailureCategory?
    ) {
        self.availability = availability
        self.primaryPercent = primaryPercent
        self.freshness = freshness
        self.recoveryCategory = recoveryCategory
    }
}

public enum AntigravityPresentationProjection {
    public static func make(
        snapshot: AntigravityQuotaSnapshot?,
        failure: AntigravityRefreshFailure?
    ) -> AntigravityPresentationState {
        guard let snapshot else {
            return AntigravityPresentationState(
                availability: failure == nil ? .loading : .unavailable,
                primaryPercent: nil,
                freshness: .neverUpdated,
                recoveryCategory: failure?.category
            )
        }

        let primaryBucket = snapshot.primaryMinimumBucket
        let availability: PresentationAvailability = primaryBucket == nil ? .empty : .content
        let freshness: PresentationFreshness = failure == nil
            ? .current(lastUpdate: snapshot.capturedAt)
            : .cachedFailure(lastSuccess: snapshot.capturedAt)
        return AntigravityPresentationState(
            availability: availability,
            primaryPercent: primaryBucket?.remainingPercent,
            freshness: freshness,
            recoveryCategory: nil
        )
    }
}
