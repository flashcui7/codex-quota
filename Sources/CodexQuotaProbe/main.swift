import CodexQuotaCore
import CodexQuotaRuntime
import Foundation

@main
struct CodexQuotaProbe {
    static func main() async {
        guard let executableURL = CodexExecutableLocator.installedURL() else {
            print("CODEX_QUOTA_PROBE_ERROR codex-not-installed")
            return
        }

        do {
            let response = try await CodexAppServerReader(executableURL: executableURL).readRateLimits()
            let snapshot = QuotaProjection.project(response, capturedAt: Date())
            for item in snapshot.items {
                let reset = item.resetsAt.map { String(Int($0.timeIntervalSince1970)) } ?? "none"
                print("ITEM \(item.shortName) remaining=\(item.remainingPercent) reset=\(reset)")
            }
            let expiry = snapshot.resetCredits.earliestExpiry
                .map { String(Int($0.timeIntervalSince1970)) } ?? "none"
            print("RESET_CREDITS count=\(snapshot.resetCredits.availableCount) earliest_expiry=\(expiry)")
            print("CODEX_QUOTA_PROBE_PASS")
        } catch let error as QuotaReaderError {
            print("CODEX_QUOTA_PROBE_ERROR \(String(describing: error))")
        } catch {
            print("CODEX_QUOTA_PROBE_ERROR unknown")
        }
    }
}
