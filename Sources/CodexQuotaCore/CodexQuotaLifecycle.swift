import Foundation

public enum CodexQuotaLifecycleEvent: Equatable, Sendable {
    case bootstrap(codexRunning: Bool, suppressed: Bool)
    case codexLaunched
    case codexTerminated(lastInstance: Bool)
}

public enum CodexQuotaLifecycleAction: Equatable, Sendable {
    case launchQuota
    case terminateQuota
    case clearSuppression
}

public enum CodexQuotaLifecyclePolicy {
    public static func actions(
        for event: CodexQuotaLifecycleEvent
    ) -> [CodexQuotaLifecycleAction] {
        switch event {
        case .bootstrap(let codexRunning, let suppressed):
            if !codexRunning {
                return suppressed ? [.clearSuppression] : []
            }
            return suppressed ? [] : [.launchQuota]
        case .codexLaunched:
            return [.clearSuppression, .launchQuota]
        case .codexTerminated(let lastInstance):
            return lastInstance ? [.terminateQuota, .clearSuppression] : []
        }
    }
}

public struct LifecycleSuppressionStore {
    public static let markerFilename = "suppress-until-codex-relaunch"

    private let directoryURL: URL
    private let fileManager: FileManager

    public init(
        directoryURL: URL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!.appending(path: "CodexQuota", directoryHint: .isDirectory),
        fileManager: FileManager = .default
    ) {
        self.directoryURL = directoryURL
        self.fileManager = fileManager
    }

    public var isSuppressed: Bool {
        fileManager.fileExists(atPath: markerURL.path)
    }

    public func markSuppressed() throws {
        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        try Data().write(to: markerURL, options: .atomic)
    }

    public func clear() throws {
        guard isSuppressed else { return }
        try fileManager.removeItem(at: markerURL)
    }

    private var markerURL: URL {
        directoryURL.appending(path: Self.markerFilename)
    }
}
