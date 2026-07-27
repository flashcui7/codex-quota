import Foundation
import CodexQuotaCore

enum SharedContainer {
    static let appGroup = SharedQuotaConfiguration.appGroup

    static var directoryURL: URL {
        #if CODEX_QUOTA_STANDALONE_DEV
        return applicationSupportURL
        #else
        if let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroup
        ) {
            return groupURL
        }
        fatalError("Codex 额度缺少 App Group 容器，请检查签名与 entitlements。")
        #endif
    }

    private static var applicationSupportURL: URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        return support.appending(path: "CodexQuota", directoryHint: .isDirectory)
    }
}
