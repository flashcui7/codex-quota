import AppKit
import CodexQuotaRuntime
import Darwin
import SwiftUI

@main
enum CodexQuotaMain {
    @MainActor
    static func main() async {
        // The uninstaller must clean the OS queue using this app's bundle identity.
        // This path never creates AppModel, starts the launcher, or asks permission.
        if ProcessInfo.processInfo.arguments.contains("--clear-reset-credit-notifications") {
            do {
                let coordinator = ResetCreditReminderCoordinator(directoryURL: SharedContainer.directoryURL)
                try await coordinator.clearForUninstall()
                print("CODEX_QUOTA_NOTIFICATIONS_CLEARED")
                exit(0)
            } catch {
                fputs("Could not clear Codex Quota notifications. App was not removed.\n", stderr)
                exit(1)
            }
        }
        CodexQuotaApp.main()
    }
}
