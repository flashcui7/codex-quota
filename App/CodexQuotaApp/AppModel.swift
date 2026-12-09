import AppKit
import CodexQuotaCore
import CodexQuotaRuntime
import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    private static let selectedProviderDefaultsKey = "quota.selectedProvider"
    private static let menuBarDisplayModeDefaultsKey = "quota.menuBarDisplayMode"

    // MARK: - Codex state
    private(set) var snapshot: QuotaSnapshot?
    private(set) var failure: RefreshFailure?
    private(set) var isRefreshing = false
    private(set) var remindersEnabled = false
    private(set) var isChangingReminders = false
    private(set) var reminderStatusMessage: String?
    var reminderAlert: String?
    private(set) var creditFocusRequest: UUID?

    // MARK: - Antigravity state
    private(set) var antigravitySnapshot: AntigravityQuotaSnapshot?
    private(set) var antigravityFailure: AntigravityRefreshFailure?
    private(set) var isRefreshingAntigravity = false

    // MARK: - Multi-provider selection & running state
    private(set) var isCodexRunning: Bool
    private(set) var isAntigravityRunning: Bool
    private(set) var selectedProvider: QuotaProvider
    private(set) var menuBarDisplayMode: MenuBarDisplayMode

    private(set) var activation: QuotaAppActivation
    @ObservationIgnored weak var overviewWindow: NSWindow?

    private let store: FileSnapshotStore
    private let antigravityStore: FileAntigravitySnapshotStore
    private let reminders: ResetCreditReminderCoordinator
    private let userDefaults: UserDefaults

    private let scheduler = RefreshScheduler(
        interval: CodexQuotaRefreshTiming.fallbackInterval
    )
    private let antigravityScheduler = RefreshScheduler(
        interval: CodexQuotaRefreshTiming.fallbackInterval
    )
    private let resetScheduler = ResetBoundaryRefreshScheduler()
    private let antigravityResetScheduler = ResetBoundaryRefreshScheduler()

    @ObservationIgnored private let activityMonitor: CodexSessionActivityMonitor
    @ObservationIgnored private let antigravityActivityMonitor: CodexSessionActivityMonitor

    private var coordinator: RefreshCoordinator?
    private var reader: CodexAppServerReader?
    private var antigravityCoordinator: AntigravityRefreshCoordinator?
    private var antigravityReader: AntigravityUsageReader?

    private var isTerminating = false
    private var startupTask: Task<Void, Never>?
    private var startupCompleted = false
    private var followingStarted = false
    private var inspectionWindowClosed = false
    private var overviewRefreshRequested = false
    private var refreshWaiters: [CheckedContinuation<Void, Never>] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var powerState = AutomaticRefreshPowerState()
    private var antigravityPowerState = AutomaticRefreshPowerState()
    private var powerObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var activityDebouncer: ActivityRefreshDebouncer!
    @ObservationIgnored private var antigravityActivityDebouncer: ActivityRefreshDebouncer!

    var presentation: PresentationState {
        PresentationProjection.make(snapshot: snapshot, failure: failure)
    }

    var antigravityPresentation: AntigravityPresentationState {
        AntigravityPresentationProjection.make(
            snapshot: antigravitySnapshot,
            failure: antigravityFailure
        )
    }

    var showsMenuBar: Bool { activation.showsMenuBar }

    var effectiveSingleSlotProvider: QuotaProvider {
        QuotaProviderPresentationPolicy.resolvedSingleSlotProvider(
            selected: selectedProvider,
            codexRunning: isCodexRunning,
            antigravityRunning: isAntigravityRunning
        )
    }

    var showsPrimaryMenuBarSlot: Bool {
        QuotaProviderPresentationPolicy.showsCodexSlot(
            showsMenuBar: showsMenuBar,
            displayMode: menuBarDisplayMode,
            codexRunning: isCodexRunning,
            antigravityRunning: isAntigravityRunning
        )
    }

    var showsAntigravityMenuBarSlot: Bool {
        QuotaProviderPresentationPolicy.showsAntigravitySlot(
            showsMenuBar: showsMenuBar,
            displayMode: menuBarDisplayMode,
            antigravityRunning: isAntigravityRunning
        )
    }

    var isAnyRefreshing: Bool {
        isRefreshing || isRefreshingAntigravity
    }

    func isRefreshingProvider(_ provider: QuotaProvider) -> Bool {
        switch provider {
        case .codex: isRefreshing
        case .antigravity: isRefreshingAntigravity
        }
    }

    init(
        directoryURL: URL = SharedContainer.directoryURL,
        activation: QuotaAppActivation? = nil,
        quotaReader: (any QuotaReading)? = nil,
        antigravityQuotaReader: (any AntigravityQuotaReading)? = nil,
        notificationClient: (any ResetCreditNotificationClient)? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.userDefaults = userDefaults
        store = FileSnapshotStore(directoryURL: directoryURL)
        antigravityStore = FileAntigravitySnapshotStore(directoryURL: directoryURL)
        if let notificationClient {
            reminders = ResetCreditReminderCoordinator(directoryURL: directoryURL, client: notificationClient)
        } else {
            reminders = ResetCreditReminderCoordinator(directoryURL: directoryURL)
        }

        let codexRunning = Self.checkCodexRunning
        let antigravityRunning = Self.checkAntigravityRunning
        self.isCodexRunning = codexRunning
        self.isAntigravityRunning = antigravityRunning

        let savedProvider = userDefaults.string(forKey: Self.selectedProviderDefaultsKey)
            .flatMap(QuotaProvider.init(rawValue:))
        self.selectedProvider = QuotaProviderPresentationPolicy.initialSelectedProvider(
            saved: savedProvider,
            codexRunning: codexRunning,
            antigravityRunning: antigravityRunning
        )

        let savedDisplayMode = userDefaults.string(forKey: Self.menuBarDisplayModeDefaultsKey)
            .flatMap(MenuBarDisplayMode.init(rawValue:))
        self.menuBarDisplayMode = savedDisplayMode ?? .singleSlot

        self.activation = activation ?? QuotaAppActivation(
            backgroundLaunch: ProcessInfo.processInfo.arguments.contains("--follow-codex"),
            codexRunning: codexRunning || antigravityRunning,
            suppressed: LifecycleSuppressionStore().isSuppressed
        )

        activityMonitor = CodexSessionActivityMonitor(
            directoryURL: AppModel.codexSessionsURL
        )
        antigravityActivityMonitor = CodexSessionActivityMonitor(
            directoryURL: AppModel.antigravityConversationsURL
        )

        if let quotaReader {
            coordinator = RefreshCoordinator(reader: quotaReader, store: store)
        } else if let executableURL = CodexExecutableLocator.installedURL() {
            let reader = CodexAppServerReader(executableURL: executableURL)
            self.reader = reader
            coordinator = RefreshCoordinator(reader: reader, store: store)
        }

        if let antigravityQuotaReader {
            antigravityCoordinator = AntigravityRefreshCoordinator(
                reader: antigravityQuotaReader,
                store: antigravityStore
            )
        } else if quotaReader == nil, let agyURL = AntigravityExecutableLocator.installedURL() {
            let reader = AntigravityUsageReader(executableURL: agyURL)
            self.antigravityReader = reader
            antigravityCoordinator = AntigravityRefreshCoordinator(
                reader: reader,
                store: antigravityStore
            )
        }

        activityDebouncer = ActivityRefreshDebouncer(
            delay: CodexQuotaRefreshTiming.activityDebounce
        ) { [weak self] in
            await self?.refresh(intent: .automatic)
        }
        antigravityActivityDebouncer = ActivityRefreshDebouncer(
            delay: CodexQuotaRefreshTiming.activityDebounce
        ) { [weak self] in
            await self?.refreshAntigravity(intent: .automatic)
        }
    }

    func selectProvider(_ provider: QuotaProvider) {
        guard selectedProvider != provider else { return }
        selectedProvider = provider
        userDefaults.set(provider.rawValue, forKey: Self.selectedProviderDefaultsKey)
    }

    func setMenuBarDisplayMode(_ mode: MenuBarDisplayMode) {
        guard menuBarDisplayMode != mode else { return }
        menuBarDisplayMode = mode
        userDefaults.set(mode.rawValue, forKey: Self.menuBarDisplayModeDefaultsKey)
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
                let codexState = try? await self.store.loadState()
                self.snapshot = codexState?.snapshot
                self.failure = codexState?.failure

                let agyState = try? await self.antigravityStore.loadState()
                self.antigravitySnapshot = agyState?.snapshot
                self.antigravityFailure = agyState?.failure

                await self.reloadReminderStatus()
                if self.activation.mode == .following {
                    await self.startFollowing()
                } else if !self.inspectionWindowClosed {
                    await self.refreshAll(intent: .manual)
                }
                self.startupCompleted = true
                self.exitAfterInspectionIfIdle()
            }
            startupTask = newTask
            task = newTask
        }
        await task.value
    }

    func refreshAll(intent: RefreshIntent) async {
        async let codexTask: Void = refresh(intent: intent)
        async let agyTask: Void = refreshAntigravity(intent: intent)
        _ = await (codexTask, agyTask)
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

    func refreshAntigravity(intent: RefreshIntent) async {
        guard !isTerminating else { return }
        if case .automatic = intent,
           antigravityPowerState.isSuspended || activation.mode != .following {
            return
        }
        guard !inspectionWindowClosed || activation.mode == .following else { return }
        guard !isRefreshingAntigravity else { return }

        if antigravityCoordinator == nil, let agyURL = AntigravityExecutableLocator.installedURL() {
            let reader = AntigravityUsageReader(executableURL: agyURL)
            self.antigravityReader = reader
            antigravityCoordinator = AntigravityRefreshCoordinator(
                reader: reader,
                store: antigravityStore
            )
        }
        guard let antigravityCoordinator else {
            let missing = AntigravityRefreshFailure(category: .cliNotInstalled, recordedAt: Date())
            antigravityFailure = missing
            let state = (try? await antigravityStore.loadState()) ?? .empty
            try? await antigravityStore.saveState(
                AntigravityStoreState(snapshot: state.snapshot, failure: missing)
            )
            return
        }

        antigravityPowerState.refreshDidStart()
        isRefreshingAntigravity = true
        let result = await antigravityCoordinator.refresh(intent: intent)
        antigravitySnapshot = result.snapshot
        antigravityFailure = result.failure
        if result.failure == nil, let snapshot = result.snapshot {
            await scheduleAntigravityResetBoundaryIfNeeded(for: snapshot)
        }
        isRefreshingAntigravity = false
        if activation.mode == .following,
           antigravityPowerState.wakeRefreshPending, !antigravityPowerState.isSuspended {
            await refreshAntigravity(intent: .automatic)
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
        if needsSeparateRefresh { await refreshAll(intent: .manual) }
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
        antigravityReader?.cancel()
        let center = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers + powerObservers { center.removeObserver(observer) }
        workspaceObservers.removeAll()
        powerObservers.removeAll()
    }

    private func exitAfterInspectionIfIdle() {
        guard inspectionWindowClosed, startupCompleted, !isRefreshing, !isRefreshingAntigravity,
              activation.shouldExitAfterWindowCloses else { return }
        NSApp.terminate(nil)
    }

    private func startFollowing() async {
        guard !followingStarted, activation.mode == .following else { return }
        followingStarted = true
        await activityMonitor.start { [weak self] in await self?.handleSessionActivity() }
        await antigravityActivityMonitor.start { [weak self] in
            await self?.handleAntigravitySessionActivity()
        }
        installPowerObservers()
        await scheduler.start { [weak self] in await self?.refresh(intent: .automatic) }
        await antigravityScheduler.start { [weak self] in
            await self?.refreshAntigravity(intent: .automatic)
        }
    }

    private func installWorkspaceObservers() {
        guard workspaceObservers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let bundleID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                .bundleIdentifier,
                WatchedAppBundleIdentifiers.all.contains(bundleID)
            else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isCodexRunning = Self.checkCodexRunning
                self.isAntigravityRunning = Self.checkAntigravityRunning
                let updatedProvider = QuotaProviderPresentationPolicy.providerAfterAppLaunch(
                    launchedBundleID: bundleID,
                    current: self.selectedProvider,
                    codexRunning: self.isCodexRunning,
                    antigravityRunning: self.isAntigravityRunning
                )
                if updatedProvider != self.selectedProvider {
                    self.selectedProvider = updatedProvider
                }
                if self.activation.codexDidLaunch() {
                    try? LifecycleSuppressionStore().clear()
                    await self.run()
                    await self.startFollowing()
                }
                if bundleID == WatchedAppBundleIdentifiers.codex {
                    await self.refresh(intent: .automatic)
                } else if bundleID == WatchedAppBundleIdentifiers.antigravity {
                    await self.refreshAntigravity(intent: .automatic)
                }
            }
        })
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let bundleID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                .bundleIdentifier,
                WatchedAppBundleIdentifiers.all.contains(bundleID)
            else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isCodexRunning = Self.checkCodexRunning
                self.isAntigravityRunning = Self.checkAntigravityRunning
                let updatedProvider = QuotaProviderPresentationPolicy.providerAfterAppTermination(
                    current: self.selectedProvider,
                    codexRunning: self.isCodexRunning,
                    antigravityRunning: self.isAntigravityRunning
                )
                if updatedProvider != self.selectedProvider {
                    self.selectedProvider = updatedProvider
                }
                let anyRunning = self.isCodexRunning || self.isAntigravityRunning
                self.activation.codexDidTerminate(lastInstance: !anyRunning)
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

    private func handleAntigravitySessionActivity() async {
        guard !antigravityPowerState.isSuspended else { return }
        let generation = antigravityPowerState.generation
        await antigravityActivityDebouncer.signal(generation: generation)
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

    private func scheduleAntigravityResetBoundaryIfNeeded(
        for snapshot: AntigravityQuotaSnapshot
    ) async {
        guard activation.mode == .following, !antigravityPowerState.isSuspended,
              let nextFallbackAt = await antigravityScheduler.nextRefreshAt
        else {
            await antigravityResetScheduler.cancel()
            return
        }
        await antigravityResetScheduler.schedule(
            boundaries: snapshot.visibleResetBoundaries,
            capturedAt: snapshot.capturedAt,
            nextFallbackAt: nextFallbackAt
        ) { [weak self] in
            await self?.refreshAntigravity(intent: .automatic)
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
        if powerState.suspend() {
            await activityDebouncer.cancel(through: powerState.generation)
            await scheduler.cancel()
            await resetScheduler.cancel()
        }
        if antigravityPowerState.suspend() {
            await antigravityActivityDebouncer.cancel(through: antigravityPowerState.generation)
            await antigravityScheduler.cancel()
            await antigravityResetScheduler.cancel()
        }
    }

    private func resumeAutomaticRefresh() async {
        if powerState.resume() {
            await scheduler.start { [weak self] in
                await self?.refresh(intent: .automatic)
            }
        }
        if antigravityPowerState.resume() {
            await antigravityScheduler.start { [weak self] in
                await self?.refreshAntigravity(intent: .automatic)
            }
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

    private static var antigravityConversationsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: ".gemini/antigravity/conversations", directoryHint: .isDirectory)
    }

    private static var checkCodexRunning: Bool {
        !NSRunningApplication.runningApplications(
            withBundleIdentifier: WatchedAppBundleIdentifiers.codex
        ).isEmpty
    }

    private static var checkAntigravityRunning: Bool {
        !NSRunningApplication.runningApplications(
            withBundleIdentifier: WatchedAppBundleIdentifiers.antigravity
        ).isEmpty
    }
}
