import Foundation

public enum SharedQuotaConfiguration {
    public static let appGroup = "group.com.cui.codexquota"
    public static let overviewURL = "codex-quota://overview"

    public static func isOverviewURL(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }
        return components.scheme == "codex-quota"
            && components.host == "overview"
            && components.path.isEmpty
            && components.query == nil
            && components.fragment == nil
            && components.user == nil
            && components.password == nil
            && components.port == nil
    }
}
