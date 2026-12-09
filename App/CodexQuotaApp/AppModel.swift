import AppKit
import CodexQuotaCore
import CodexQuotaRuntime
import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    private(set) var snapshot: QuotaSnapshot?
    private(set) var failure: RefreshFailure?
    private(set) var isRefreshing = false
    private(set) var remindersEnabled = false
    private(set) var isChangingReminders = false
    private(set) var reminderStatusMessage: String?
    var reminderAlert: String?
    private(set) var creditFocusRequest: UUID?
    private(set) var activation: QuotaAppActivation
    @ObservationIgnored weak var overviewWindow: NSWindow?

    private let store: FileSnapshotStore
    private let reminders: ResetCreditReminderCoordinator
    private let scheduler = RefreshScheduler(
        interval: CodexQuotaRefreshTiming.fallbackInterval
    )
    private let resetScheduler = ResetBoundaryRefreshScheduler()
    @ObservationIgnored private let activityMonitor: CodexSessionActivityMonitor
    private var coordinator: RefreshCoordinator?
    private var reader: CodexAppServerReader?
    private var isTerminating = false
    private var startupTask: Task<Void, Never>?
    private var startupCompleted = false
    private var followingStarted = false
    private var inspectionWindowClosed = false
    private var overviewRefreshRequested = false
    private var refreshWaiters: [CheckedContinuation<Void, Never>] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var powerState = AutomaticRefreshPowerState()
    private var powerObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var activityDebouncer: ActivityRefreshDebouncer!

    var presentation: PresentationState {
        PresentationProjection.make(snapshot: snapshot, failure: failure)
    }

    var showsMenuBar: Bool { activation.showsMenuBar }

    init(
        directoryURL: URL = SharedContainer.directoryURL,
        activation: QuotaAppActivation? = nil,
        quotaReader: (any QuotaReading)? = nil,
        notificationClient: (any ResetCreditNotificationClient)? = nil
    ) {
        store = FileSnapshotStore(directoryURL: directoryURL)
        if let notificationClient {
            reminders = ResetCreditReminderCoordinator(directoryURL: directoryURL, client: notificationClient)
        } else {
            reminders = ResetCreditReminderCoordinator(directoryURL: directoryURL)
        }
        self.activation = activation ?? QuotaAppActivation(
            backgroundLaunch: ProcessInfo.processInfo.arguments.contains("--follow-codex"),
            codexRunning: Self.isCodexRunning,
            suppressed: LifecycleSuppressionStore().isSuppressed
        )
        activityMonitor = CodexSessionActivityMonitor(
            directoryURL: AppModel.codexSessionsURL
        )
        if let quotaReader {
            coordinator = RefreshCoordinator(reader: quotaReader, store: store)
        } else if let executableURL = CodexExecutableLocator.installedURL() {
            let reader = CodexAppServerReader(executableURL: executableURL)
            self.reader = reader
            coordinator = RefreshCoordinator(
                reader: reader,
                store: store
            )
        }
        activityDebouncer = ActivityRefreshDebouncer(
            delay: CodexQuotaRefreshTiming.activityDebounce
        ) { [weak self] in
            await self?.refresh(intent: .automatic)
        }
    }

    func run() async {
        let task: Task<Void, Never>
        if let startupTask {
            task = startupTask
        } else {
            let newTask = Task { @MainActor [weak self] in
                guard let self else { return }
                self.installWorkspaceObservers()
                guard self.activation.mode != .exit else {
                    NSApp.terminate(nil)
                    return
                }
                let state = try? await self.store.loadState()
                self.snapshot = state?.snapshot
                self.failure = state?.failure
                await self.reloadReminderStatus()
                if self.activation.mode == .following {
                    await self.startFollowing()
                } else if !self.inspectionWindowClosed {
                    await self.refresh(intent: .manual)
                }
                self.startupCompleted = true
                self.exitAfterInspectionIfIdle()
            }
            startupTask = newTask
            task = newTask
        }
        await task.value
    }

    func refresh(intent: RefreshIntent) async {
        guard !isTerminating else { return }
        if case .automatic = intent,
           powerState.isSuspended || activation.mode != .following {
            return
        }
        guard !inspectionWindowClosed || activation.mode == .following else { return }
        guard !isRefreshing else { return }
        if coordinator == nil, let executableURL = CodexExecutableLocator.installedURL() {
            let reader = CodexAppServerReader(executableURL: executableURL)
            self.reader = reader
            coordinator = RefreshCoordinator(
                reader: reader,
                store: store
            )
        }
        guard let coordinator else {
            let missing = RefreshFailure(category: .codexNotInstalled, recordedAt: Date())
            failure = missing
            let state = (try? await store.loadState()) ?? .empty
            try? await store.saveState(
                QuotaStoreState(snapshot: state.snapshot, failure: missing)
            )
            return
        }

        powerState.refreshDidStart()
        isRefreshing = true
        let result = await coordinator.refresh(intent: intent)
        snapshot = result.snapshot
        failure = result.failure
        if result.failure == nil, let snapshot = result.snapshot {
            await scheduleResetBoundaryIfNeeded(for: snapshot)
        }
        do {
            try await reminders.reconcile(snapshot: result.snapshot, failure: result.failure)
            await reloadReminderStatus()
        } catch {
            reminderStatusMessage = "到期提醒暂未能更新"
        }
        isRefreshing = false
        let waiters = refreshWaiters
        refreshWaiters.removeAll()
        for waiter in waiters { waiter.resume() }
        if activation.mode == .following,
           powerState.wakeRefreshPending, !powerState.isSuspended {
            await refresh(intent: .automatic)
        }
        exitAfterInspectionIfIdle()
    }

    func setRemindersEnabled(_ enabled: Bool) async {
        guard !isChangingReminders else { return }
        isChangingReminders = true
        defer { isChangingReminders = false }
        do {
            let status = try await reminders.setEnabled(enabled)
            remindersEnabled = status.isEnabled
            reminderStatusMessage = status.authorization == .denied ? "到期提醒未开启：系统通知已关闭" : nil
            if enabled && !status.isEnabled {
                reminderAlert = "通知未开启。请在“系统设置 → 通知 → Codex 额度”中允许通知，然后重新开启提醒。"
            } else if enabled {
                // An in-flight read may have reconciled while the toggle was still off.
                // Wait for it before the explicit enable-time read instead of dropping that read.
                if isRefreshing {
                    await withCheckedContinuation { refreshWaiters.append($0) }
                }
                await refresh(intent: .manual)
                if failure != nil {
                    reminderAlert = "提醒已开启，但暂时无法确认到期信息。下次更新成功后会自动安排。"
                } else if reminderStatusMessage != nil {
                    reminderAlert = "到期提醒暂未能安排，请稍后重试。"
                }
            }
        } catch {
            reminderStatusMessage = "到期提醒暂不可用"
            reminderAlert = "未能完成提醒设置，请稍后重试。"
            await reloadReminderStatus()
        }
    }

    func reloadReminderStatus() async {
        do {
            let status = try await reminders.status()
            remindersEnabled = status.isEnabled
            reminderStatusMessage = status.authorization == .denied ? "到期提醒未开启：系统通知已关闭" : nil
        } catch {
            reminderStatusMessage = "到期提醒暂不可用"
        }
    }

    func prepareOverview(focusResetCredits: Bool) {
        activation.requestInspection()
        inspectionWindowClosed = false
        overviewRefreshRequested = startupCompleted
        if focusResetCredits { creditFocusRequest = UUID() }
    }

    func overviewDidOpen() async {
        let needsSeparateRefresh = overviewRefreshRequested
        overviewRefreshRequested = false
        await run()
        if needsSeparateRefresh { await refresh(intent: .manual) }
    }

    func consumeCreditFocus(_ request: UUID) {
        if creditFocusRequest == request { creditFocusRequest = nil }
    }

    func overviewDidClose() {
        overviewWindow = nil
        inspectionWindowClosed = true
        exitAfterInspectionIfIdle()
    }

    func prepareForTermination() {
        isTerminating = true
        reader?.cancel()
        let center = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers + powerObservers { center.removeObserver(observer) }
        workspaceObservers.removeAll()
        powerObservers.removeAll()
    }

    private func exitAfterInspectionIfIdle() {
        guard inspectionWindowClosed, startupCompleted, !isRefreshing,
              activation.shouldExitAfterWindowCloses else { return }
        NSApp.terminate(nil)
    }

    private func startFollowing() async {
        guard !followingStarted, activation.mode == .following else { return }
        followingStarted = true
        await activityMonitor.start { [weak self] in await self?.handleSessionActivity() }
        installPowerObservers()
        await scheduler.start { [weak self] in await self?.refresh(intent: .automatic) }
    }

    private func installWorkspaceObservers() {
        guard workspaceObservers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                .bundleIdentifier == "com.openai.codex" else { return }
            Task { @MainActor [weak self] in
                guard let self, self.activation.codexDidLaunch() else { return }
                try? LifecycleSuppressionStore().clear()
                await self.run()
                await self.startFollowing()
            }
        })
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                .bundleIdentifier == "com.openai.codex" else { return }
            Task { @MainActor [weak self] in
                self?.activation.codexDidTerminate(lastInstance: !Self.isCodexRunning)
            }
        })
    }

    func suppressUntilNextCodexLaunchAndTerminate() {
        try? LifecycleSuppressionStore().markSuppressed()
        NSApp.terminate(nil)
    }

    private func handleSessionActivity() async {
        guard !powerState.isSuspended else { return }
        let generation = powerState.generation
        await activityDebouncer.signal(generation: generation)
    }

    private func scheduleResetBoundaryIfNeeded(
        for snapshot: QuotaSnapshot
    ) async {
        guard activation.mode == .following, !powerState.isSuspended,
              let nextFallbackAt = await scheduler.nextRefreshAt
        else {
            await resetScheduler.cancel()
            return
        }
        await resetScheduler.schedule(
            snapshot: snapshot,
            nextFallbackAt: nextFallbackAt
        ) { [weak self] in
            await self?.refresh(intent: .automatic)
        }
    }

    private func installPowerObservers() {
        guard powerObservers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
        ] {
            powerObservers.append(
                center.addObserver(
                    forName: name,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor in
                        await self?.suspendAutomaticRefresh()
                    }
                }
            )
        }
        for name in [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification,
        ] {
            powerObservers.append(
                center.addObserver(
                    forName: name,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor in
                        await self?.resumeAutomaticRefresh()
                    }
                }
            )
        }
    }

    private func suspendAutomaticRefresh() async {
        guard powerState.suspend() else { return }
        await activityDebouncer.cancel(through: powerState.generation)
        await scheduler.cancel()
        await resetScheduler.cancel()
    }

    private func resumeAutomaticRefresh() async {
        guard powerState.resume() else { return }
        await scheduler.start { [weak self] in
            await self?.refresh(intent: .automatic)
        }
    }

    private static var codexSessionsURL: URL {
        let home: URL
        if let configured = ProcessInfo.processInfo.environment["CODEX_HOME"],
           !configured.isEmpty {
            home = URL(fileURLWithPath: configured, isDirectory: true)
        } else {
            home = FileManager.default.homeDirectoryForCurrentUser
                .appending(path: ".codex", directoryHint: .isDirectory)
        }
        return home.appending(path: "sessions", directoryHint: .isDirectory)
    }

    private static var isCodexRunning: Bool {
        !NSRunningApplication.runningApplications(
            withBundleIdentifier: "com.openai.codex"
        ).isEmpty
    }
}
