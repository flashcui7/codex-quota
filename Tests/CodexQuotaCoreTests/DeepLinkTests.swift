import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Overview deep link")
struct DeepLinkTests {
    @Test("Only the single overview URL is accepted")
    func validatesOverviewURL() {
        #expect(SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://overview")!))
        #expect(!SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://other")!))
        #expect(!SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://overview/extra")!))
        #expect(!SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://overview?mode=other")!))
        #expect(!SharedQuotaConfiguration.isOverviewURL(URL(string: "https://overview")!))
    }
}
