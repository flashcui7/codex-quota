import AppKit
import CodexQuotaCore
import UserNotifications

@MainActor
final class QuotaApplicationDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    static weak var current: QuotaApplicationDelegate?
    private var openingOverview = false
    private var requestedOverview = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        Self.current = self
        // Registered before SwiftUI tasks, so cold-start notification responses are retained.
        UNUserNotificationCenter.current().delegate = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !ProcessInfo.processInfo.arguments.contains("--follow-codex"), !requestedOverview {
            openOverview(focusResetCredits: false)
        }
        Task { await AppModel.shared.run() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { openOverview(focusResetCredits: false) }
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { await AppModel.shared.reloadReminderStatus() }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        AppModel.shared.prepareForTermination()
        return .terminateNow
    }

    func overviewWindowAttached() { openingOverview = false }

    func openOverview(focusResetCredits: Bool) {
        requestedOverview = true
        let model = AppModel.shared
        model.prepareOverview(focusResetCredits: focusResetCredits)
        NSApp.activate(ignoringOtherApps: true)
        if let window = model.overviewWindow {
            window.makeKeyAndOrderFront(nil)
            Task { await model.overviewDidOpen() }
            return
        }
        guard !openingOverview else { return }
        openingOverview = true
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        // Reuse the existing strict overview route, explicitly targeting this app bundle.
        NSWorkspace.shared.open(
            [URL(string: SharedQuotaConfiguration.overviewURL)!],
            withApplicationAt: Bundle.main.bundleURL,
            configuration: configuration
        ) { [weak self] _, error in
            guard error != nil else { return }
            Task { @MainActor [weak self] in
                self?.openingOverview = false
                let alert = NSAlert()
                alert.messageText = "暂时无法打开额度窗口"
                alert.informativeText = "请稍后从菜单栏的“更多”中重试。"
                alert.runModal()
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let request = response.notification.request
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           request.identifier.hasPrefix("codexquota.reset-credit."),
           request.content.categoryIdentifier == "codexquota.reset-credits" {
            await MainActor.run {
                self.openOverview(focusResetCredits: true)
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let owned = notification.request.identifier.hasPrefix("codexquota.reset-credit.")
            && notification.request.content.categoryIdentifier == "codexquota.reset-credits"
        completionHandler(owned ? [.banner, .list] : [])
    }
}
