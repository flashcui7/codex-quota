import AppKit
import CodexQuotaCore
import Foundation

@MainActor
final class CodexQuotaLauncher {
    private static let watchedBundleIdentifiers = WatchedAppBundleIdentifiers.all
    private static let quotaBundleIdentifier = "com.cui.codexquota"
    private static let quotaApplicationURL = URL(
        fileURLWithPath: "/Applications/Codex 额度.app",
        isDirectory: true
    )

    private let workspace = NSWorkspace.shared
    private let suppressionStore = LifecycleSuppressionStore()
    private var observers: [NSObjectProtocol] = []

    func run() {
        let center = workspace.notificationCenter
        observers.append(
            center.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let bundleIdentifier = (
                    notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                        as? NSRunningApplication
                )?.bundleIdentifier
                Task { @MainActor [weak self] in
                    self?.applicationDidLaunch(
                        bundleIdentifier: bundleIdentifier
                    )
                }
            }
        )
        observers.append(
            center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                let bundleIdentifier = (
                    notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                        as? NSRunningApplication
                )?.bundleIdentifier
                Task { @MainActor [weak self] in
                    self?.applicationDidTerminate(
                        bundleIdentifier: bundleIdentifier
                    )
                }
            }
        )

        apply(
            .bootstrap(
                codexRunning: isAnyWatchedAppRunning,
                suppressed: suppressionStore.isSuppressed
            )
        )
        RunLoop.main.run()
    }

    private func applicationDidLaunch(bundleIdentifier: String?) {
        guard let bundleIdentifier,
              Self.watchedBundleIdentifiers.contains(bundleIdentifier)
        else { return }
        apply(.codexLaunched)
    }

    private func applicationDidTerminate(bundleIdentifier: String?) {
        guard let bundleIdentifier,
              Self.watchedBundleIdentifiers.contains(bundleIdentifier)
        else { return }
        apply(.codexTerminated(lastInstance: !isAnyWatchedAppRunning))
    }

    private var isAnyWatchedAppRunning: Bool {
        Self.watchedBundleIdentifiers.contains { bundleID in
            !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
        }
    }

    private func apply(_ event: CodexQuotaLifecycleEvent) {
        for action in CodexQuotaLifecyclePolicy.actions(for: event) {
            switch action {
            case .launchQuota:
                launchQuota()
            case .terminateQuota:
                terminateQuota()
            case .clearSuppression:
                try? suppressionStore.clear()
            }
        }
    }

    private func launchQuota() {
        guard NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.quotaBundleIdentifier
        ).isEmpty,
              FileManager.default.fileExists(
                atPath: Self.quotaApplicationURL.path
              )
        else {
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.arguments = ["--follow-codex"]
        workspace.openApplication(
            at: Self.quotaApplicationURL,
            configuration: configuration
        )
    }

    private func terminateQuota() {
        for application in NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.quotaBundleIdentifier
        ) {
            application.terminate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if !application.isTerminated {
                    application.forceTerminate()
                }
            }
        }
    }
}

let launcher = CodexQuotaLauncher()
launcher.run()
