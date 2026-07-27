import AppKit
import CodexQuotaCore
import CodexQuotaRuntime
import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    private(set) var snapshot: QuotaSnapshot?
    private(set) var failure: RefreshFailure?
    private(set) var isRefreshing = false

    private let store: FileSnapshotStore
    private let scheduler = RefreshScheduler(
        interval: CodexQuotaRefreshTiming.fallbackInterval
    )
    private let resetScheduler = ResetBoundaryRefreshScheduler()
    @ObservationIgnored private let activityMonitor: CodexSessionActivityMonitor
    private var coordinator: RefreshCoordinator?
    private var startupTask: Task<Void, Never>?
    private var powerState = AutomaticRefreshPowerState()
    private var powerObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var activityDebouncer: ActivityRefreshDebouncer!

    var presentation: PresentationState {
        PresentationProjection.make(snapshot: snapshot, failure: failure)
    }

    init(directoryURL: URL = SharedContainer.directoryURL) {
        store = FileSnapshotStore(directoryURL: directoryURL)
        activityMonitor = CodexSessionActivityMonitor(
            directoryURL: AppModel.codexSessionsURL
        )
        if let executableURL = CodexExecutableLocator.installedURL() {
            coordinator = RefreshCoordinator(
                reader: CodexAppServerReader(executableURL: executableURL),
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
                guard Self.isCodexRunning else {
                    NSApp.terminate(nil)
                    return
                }
                let state = try? await self.store.loadState()
                self.snapshot = state?.snapshot
                self.failure = state?.failure
                await self.activityMonitor.start { [weak self] in
                    await self?.handleSessionActivity()
                }
                self.installPowerObservers()
                await self.scheduler.start { [weak self] in
                    await self?.refresh(intent: .automatic)
                }
            }
            startupTask = newTask
            task = newTask
        }
        await task.value
    }

    func refresh(intent: RefreshIntent) async {
        if case .automatic = intent, powerState.isSuspended {
            return
        }
        guard !isRefreshing else { return }
        if coordinator == nil, let executableURL = CodexExecutableLocator.installedURL() {
            coordinator = RefreshCoordinator(
                reader: CodexAppServerReader(executableURL: executableURL),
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
        isRefreshing = false
        if powerState.wakeRefreshPending, !powerState.isSuspended {
            await refresh(intent: .automatic)
        }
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
        guard !powerState.isSuspended,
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
