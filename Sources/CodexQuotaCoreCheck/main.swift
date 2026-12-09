import CodexQuotaCore
import CodexQuotaRuntime
import Foundation

enum CheckFailure: Error, CustomStringConvertible {
    case mismatch(String)

    var description: String {
        switch self {
        case .mismatch(let message): message
        }
    }
}

func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    guard condition() else { throw CheckFailure.mismatch(message) }
}

let sourceDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let fixtureDirectory = sourceDirectory
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "Fixtures/app-server")

let decoder = JSONDecoder()
let response = try decoder.decode(
    GetAccountRateLimitsResponse.self,
    from: Data(contentsOf: fixtureDirectory.appending(path: "rate-limits-weekly-and-spark.json"))
)
let snapshot = QuotaProjection.project(
    response,
    capturedAt: Date(timeIntervalSince1970: 1_784_724_400)
)

try require(snapshot.items.map(\.shortName) == ["Codex", "Spark"], "product order")
try require(snapshot.items.map(\.remainingPercent) == [90, 100], "remaining percentages")
try require(snapshot.minimum?.shortName == "Codex", "minimum product")
try require(snapshot.resetCredits.availableCount == 2, "reset-credit count")
try require(
    snapshot.resetCredits.earliestExpiry == Date(timeIntervalSince1970: 1_785_529_484),
    "earliest reset-credit expiry"
)
let creditCheckDate = Date(timeIntervalSince1970: 1_800_000_000)
let creditCheckExpiry = creditCheckDate.addingTimeInterval(60)
let creditCheckSummary = ResetCreditSummary(
    availableCount: 3,
    earliestExpiry: creditCheckExpiry,
    availableCreditExpiries: [creditCheckExpiry, creditCheckExpiry.addingTimeInterval(60), creditCheckExpiry]
)
try require(
    ResetCreditDetails(summary: creditCheckSummary, at: creditCheckDate) == .ready(batches: [
        ResetCreditBatch(count: 2, expiresAt: creditCheckExpiry),
        ResetCreditBatch(count: 1, expiresAt: creditCheckExpiry.addingTimeInterval(60)),
    ], unknownCount: 0),
    "reset credits group exact expiries in chronological order"
)
try require(
    ResetCreditDetails(summary: creditCheckSummary, at: creditCheckExpiry) == .needsRefresh,
    "elapsed reset-credit expiry hides stale detail without decrementing the official total"
)
try require(
    ResetCreditDetails(summary: ResetCreditSummary(
        availableCount: 3, earliestExpiry: creditCheckExpiry,
        availableCreditExpiries: [creditCheckExpiry, nil]
    ), at: creditCheckDate) == .ready(
        batches: [ResetCreditBatch(count: 1, expiresAt: creditCheckExpiry)], unknownCount: 2
    ),
    "missing expiry records stay unknown"
)
let legacyCreditSummary = try decoder.decode(
    ResetCreditSummary.self, from: Data("{\"availableCount\":3}".utf8)
)
try require(
    legacyCreditSummary.availableCreditExpiries == nil
        && ResetCreditDetails(summary: legacyCreditSummary, at: creditCheckDate) == .unknown,
    "legacy credit cache cannot fabricate expiry batches"
)
guard let creditCheckTimeZone = TimeZone(secondsFromGMT: 8 * 3_600) else {
    throw CheckFailure.mismatch("fixed reset-credit check time zone")
}
var creditCheckCalendar = Calendar(identifier: .gregorian)
creditCheckCalendar.timeZone = creditCheckTimeZone
guard let creditCheckReference = creditCheckCalendar.date(from: DateComponents(
    year: 2026, month: 12, day: 1
)), let firstCreditCheckExpiry = creditCheckCalendar.date(from: DateComponents(
    year: 2027, month: 1, day: 15, hour: 8, minute: 30, second: 1
)) else {
    throw CheckFailure.mismatch("fixed reset-credit check dates")
}
let secondCreditCheckExpiry = firstCreditCheckExpiry.addingTimeInterval(1)
let firstCreditCheckParts = ResetCreditDateText.parts(
    firstCreditCheckExpiry,
    relativeTo: creditCheckReference,
    differentiatingFrom: [firstCreditCheckExpiry, secondCreditCheckExpiry],
    calendar: creditCheckCalendar,
    locale: Locale(identifier: "zh_CN")
)
try require(
    firstCreditCheckParts.date.contains("2027")
        && firstCreditCheckParts.time.contains("8:30:01"),
    "reset-credit date and time parts preserve cross-year and distinct seconds"
)

let menuSnapshot = QuotaSnapshot(
    schemaVersion: 1,
    capturedAt: .distantPast,
    items: [
        QuotaItem(
            id: "codex.primary",
            shortName: "Codex",
            remainingPercent: 92,
            windowDurationMinutes: 300,
            resetsAt: nil,
            limitID: "codex",
            slot: "primary"
        ),
        QuotaItem(
            id: "codex.secondary",
            shortName: "Codex",
            remainingPercent: 84,
            windowDurationMinutes: 10_080,
            resetsAt: nil,
            limitID: "codex",
            slot: "secondary"
        ),
        QuotaItem(
            id: "codex_spark.primary",
            shortName: "Spark",
            remainingPercent: 5,
            windowDurationMinutes: 10_080,
            resetsAt: nil,
            limitID: "codex_spark",
            slot: "primary"
        ),
        QuotaItem(
            id: "future.primary",
            shortName: "Future",
            remainingPercent: 10,
            windowDurationMinutes: 10_080,
            resetsAt: nil,
            limitID: "future",
            slot: "primary"
        ),
    ],
    resetCredits: ResetCreditSummary(availableCount: 1, earliestExpiry: nil)
)
try require(
    menuSnapshot.menuItems.map(\.id) == ["codex.secondary"],
    "menu keeps only the lowest Codex slot"
)
try require(
    menuSnapshot.menuMinimum?.id == "codex.secondary",
    "menu minimum always maps to a visible product row"
)
let resetReferenceDate = Date(timeIntervalSince1970: 1_000)
let futureReset = resetReferenceDate.addingTimeInterval(60)
try require(
    QuotaItem(
        id: "reset.future",
        shortName: "Codex",
        remainingPercent: 50,
        windowDurationMinutes: 10_080,
        resetsAt: futureReset,
        limitID: "codex",
        slot: "primary"
    ).upcomingReset(at: resetReferenceDate) == futureReset,
    "future reset remains displayable"
)
try require(
    QuotaItem(
        id: "reset.past",
        shortName: "Codex",
        remainingPercent: 50,
        windowDurationMinutes: 10_080,
        resetsAt: resetReferenceDate.addingTimeInterval(-1),
        limitID: "codex",
        slot: "primary"
    ).upcomingReset(at: resetReferenceDate) == nil,
    "past reset is hidden"
)
try require(
    QuotaItem(
        id: "reset.missing",
        shortName: "Codex",
        remainingPercent: 50,
        windowDurationMinutes: 10_080,
        resetsAt: nil,
        limitID: "codex",
        slot: "primary"
    ).upcomingReset(at: resetReferenceDate) == nil,
    "missing reset is hidden"
)

let clampedWindow = RateLimitWindow(
    usedPercent: 140,
    windowDurationMins: 10_080,
    resetsAt: 1_785_323_236
)
let clampedLimit = RateLimitSnapshot(
    limitId: "codex",
    limitName: nil,
    primary: clampedWindow,
    secondary: nil
)
let clamped = QuotaProjection.project(
    GetAccountRateLimitsResponse(
        rateLimits: clampedLimit,
        rateLimitsByLimitId: ["codex": clampedLimit],
        rateLimitResetCredits: nil
    ),
    capturedAt: .distantPast
)
try require(clamped.items.map(\.remainingPercent) == [0], "percentage clamp")
try require(!clamped.items.contains { $0.windowDurationMinutes == 300 }, "no invented window")

let emptyResponse = try decoder.decode(
    GetAccountRateLimitsResponse.self,
    from: Data(contentsOf: fixtureDirectory.appending(path: "rate-limits-empty.json"))
)
let empty = QuotaProjection.project(emptyResponse, capturedAt: .distantPast)
try require(empty.items.isEmpty, "empty response remains empty")
try require(empty.minimum == nil, "empty response has no minimum")

let cachedFailurePresentation = PresentationProjection.make(
    snapshot: snapshot,
    failure: RefreshFailure(category: .unavailable, recordedAt: .distantFuture)
)
try require(cachedFailurePresentation.minimumPercent == 90, "cached failure preserves minimum")
try require(
    cachedFailurePresentation.freshness == .cachedFailure(lastSuccess: snapshot.capturedAt),
    "cached failure freshness"
)
let emptyPresentation = PresentationProjection.make(snapshot: empty, failure: nil)
try require(emptyPresentation.availability == .empty, "successful empty presentation")
try require(emptyPresentation.recoveryCategory == nil, "successful empty is not recovery")
let emptyWithCredits = QuotaSnapshot(
    schemaVersion: 1,
    capturedAt: .distantPast,
    items: [],
    resetCredits: ResetCreditSummary(availableCount: 2, earliestExpiry: nil)
)
try require(
    PresentationProjection.make(snapshot: emptyWithCredits, failure: nil).showsResetCredits,
    "empty quota keeps available reset credits"
)
try require(QuotaRingGeometry.sweepDegrees(percent: 0) == 0, "zero-percent ring")
try require(QuotaRingGeometry.sweepDegrees(percent: 25) == 90, "quarter ring")
try require(QuotaRingGeometry.sweepDegrees(percent: 84) == 302.4, "eighty-four-percent ring")
try require(QuotaRingGeometry.sweepDegrees(percent: 100) == 360, "full ring")
try require(
    QuotaRingGeometry.presentation(percent: nil).displayText == "–",
    "unknown ring label"
)
try require(
    QuotaRingGeometry.presentation(percent: 45)
        == QuotaRingPresentation(
            normalizedProgress: 0.45,
            sweepDegrees: 162,
            displayText: "45%"
        ),
    "ring presentation stays synchronized"
)
try require(
    QuotaRingGeometry.presentation(percent: 140).displayText == "100%",
    "ring label clamps high values"
)
try require(
    String(localized: QuotaWindowLabel.short(durationMinutes: 300)) == "5 小时",
    "five-hour label"
)
try require(
    String(localized: QuotaWindowLabel.short(durationMinutes: 10_080)) == "每周",
    "weekly label"
)
try require(
    String(localized: QuotaWindowLabel.short(durationMinutes: nil)) == "当前",
    "unknown-window label"
)
try require(
    SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://overview")!),
    "overview deep link"
)
try require(
    !SharedQuotaConfiguration.isOverviewURL(URL(string: "codex-quota://overview?other=1")!),
    "overview deep link rejects query"
)

var framer = JSONLineFramer()
let split = try framer.append(Data("{\"id\":1".utf8))
try require(split.isEmpty, "split JSON line")
let framed = try framer.append(Data("}\n{\"method\":\"note\"}\r\n".utf8))
try require(
    framed.map { String(decoding: $0, as: UTF8.self) } == [
        "{\"id\":1}",
        "{\"method\":\"note\"}",
    ],
    "coalesced JSON lines"
)

let responseDecoder = AppServerResponseDecoder(expectedID: 2)
let notification = try responseDecoder.consume(
    #"{"method":"remoteControl/status/changed","params":{}}"#
)
try require(
    notification == nil,
    "notification filtering"
)
let decodedEnvelope = try responseDecoder.consume(
    #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":null,"secondary":null},"rateLimitsByLimitId":{},"rateLimitResetCredits":{"availableCount":0,"credits":[]}}}"#
)
try require(decodedEnvelope?.rateLimits.limitId == "codex", "matching response decoding")

let nullCreditEnvelope = try responseDecoder.consume(
    #"{"id":2,"result":{"rateLimits":{"limitId":"codex","primary":null,"secondary":null},"rateLimitsByLimitId":{},"rateLimitResetCredits":{"availableCount":2,"credits":null}}}"#
)
try require(
    nullCreditEnvelope?.rateLimitResetCredits?.availableCount == 2,
    "null reset-credit list"
)

do {
    _ = try responseDecoder.consume(
        #"{"id":2,"error":{"code":-32000,"message":"private server detail"}}"#
    )
    throw CheckFailure.mismatch("protocol errors must fail")
} catch AppServerProtocolError.remoteFailure {
    // Expected sanitized error category.
}

let persistenceDirectory = FileManager.default.temporaryDirectory
    .appending(path: "codex-quota-core-check-\(UUID().uuidString)", directoryHint: .isDirectory)
let persistentStore = FileSnapshotStore(directoryURL: persistenceDirectory)
let persistedFailure = RefreshFailure(category: .timedOut, recordedAt: .distantPast)
let persistedState = QuotaStoreState(snapshot: snapshot, failure: persistedFailure)
try await persistentStore.saveState(persistedState)
let reloadedState = try await persistentStore.loadState()
try require(reloadedState == persistedState, "state round trip")
let persistedFilenames = try FileManager.default.contentsOfDirectory(
    atPath: persistenceDirectory.path
)
try require(
    persistedFilenames == [FileSnapshotStore.stateFilename],
    "single atomic state file"
)

let cachedStore = CheckMemoryStore(snapshot: snapshot)
let failedCoordinator = RefreshCoordinator(reader: CheckFailingReader(), store: cachedStore)
let failedRefresh = await failedCoordinator.refresh(intent: .automatic)
let cachedAfterFailure = await cachedStore.snapshot
let recordedFailure = await cachedStore.failure
try require(failedRefresh.snapshot == snapshot, "failed refresh keeps cached snapshot")
try require(cachedAfterFailure == snapshot, "failed refresh does not overwrite cache")
try require(recordedFailure?.category == .unavailable, "sanitized failure category")

let countingReader = CheckCountingReader(response: response)
let sharedStore = CheckMemoryStore()
let sharedCoordinator = RefreshCoordinator(reader: countingReader, store: sharedStore)
async let firstRefresh = sharedCoordinator.refresh(intent: .automatic)
async let secondRefresh = sharedCoordinator.refresh(intent: .manual)
_ = await (firstRefresh, secondRefresh)
let readCount = await countingReader.readCount
try require(readCount == 1, "single-flight refresh")

let schedulerCounter = CheckSchedulerCounter()
let scheduler = RefreshScheduler(interval: .milliseconds(15))
let schedulerDateRecorder = CheckDateRecorder()
await scheduler.start {
    await schedulerDateRecorder.record(await scheduler.nextRefreshAt)
    await schedulerCounter.increment()
}
await scheduler.start { await schedulerCounter.increment() }
try await Task.sleep(for: .milliseconds(40))
await scheduler.cancel()
let scheduledRefreshCount = await schedulerCounter.value
let firstScheduledFallback = await schedulerDateRecorder.first
let clearedScheduledFallback = await scheduler.nextRefreshAt
try require(scheduledRefreshCount >= 2, "persistent refresh loop")
try require(scheduledRefreshCount <= 4, "single persistent refresh loop")
try require(
    firstScheduledFallback != nil,
    "fallback publishes its next refresh date before reading"
)
try require(clearedScheduledFallback == nil, "fallback cancellation clears next date")
try require(
    CodexQuotaRefreshTiming.activityDebounce == .seconds(3),
    "three-second activity debounce"
)
try require(
    CodexQuotaRefreshTiming.fallbackInterval == .seconds(300),
    "five-minute fallback interval"
)

let debouncedCounter = CheckSchedulerCounter()
let debouncer = ActivityRefreshDebouncer(delay: .milliseconds(30)) {
    await debouncedCounter.increment()
}
await debouncer.signal()
try await Task.sleep(for: .milliseconds(10))
await debouncer.signal()
try await Task.sleep(for: .milliseconds(60))
let debouncedRefreshCount = await debouncedCounter.value
try require(debouncedRefreshCount == 1, "activity refresh debounce")
await debouncer.cancel()

let generationCounter = CheckSchedulerCounter()
let generationDebouncer = ActivityRefreshDebouncer(delay: .milliseconds(20)) {
    await generationCounter.increment()
}
await generationDebouncer.cancel(through: 1)
await generationDebouncer.signal(generation: 0)
try await Task.sleep(for: .milliseconds(40))
let staleGenerationCount = await generationCounter.value
try require(staleGenerationCount == 0, "stale activity generation is rejected")
await generationDebouncer.signal(generation: 2)
for _ in 0..<50 {
    if await generationCounter.value == 1 {
        break
    }
    try await Task.sleep(for: .milliseconds(5))
}
let wakeGenerationCount = await generationCounter.value
try require(wakeGenerationCount == 1, "wake generation activity is accepted")
await generationDebouncer.cancel()

var powerState = AutomaticRefreshPowerState()
let sleepDebounceCounter = CheckSchedulerCounter()
let sleepDebouncer = ActivityRefreshDebouncer(delay: .milliseconds(80)) {
    await sleepDebounceCounter.increment()
}
let sleepFallbackCounter = CheckSchedulerCounter()
let sleepFallback = RefreshScheduler(interval: .milliseconds(80))
let sleepResetCounter = CheckSchedulerCounter()
let sleepReset = ResetBoundaryRefreshScheduler(
    gracePeriod: 0,
    minimumDelay: .milliseconds(5)
)
let sleepResetNow = Date()
await sleepDebouncer.signal(generation: powerState.generation)
await sleepFallback.start {
    await sleepFallbackCounter.increment()
}
await sleepReset.schedule(
    snapshot: QuotaSnapshot(
        schemaVersion: 1,
        capturedAt: sleepResetNow,
        items: [
            QuotaItem(
                id: "reset.sleep",
                shortName: "Codex",
                remainingPercent: 50,
                windowDurationMinutes: 300,
                resetsAt: sleepResetNow.addingTimeInterval(0.06),
                limitID: "codex",
                slot: "primary"
            ),
        ],
        resetCredits: ResetCreditSummary(availableCount: 0, earliestExpiry: nil)
    ),
    now: sleepResetNow,
    nextFallbackAt: sleepResetNow.addingTimeInterval(0.5)
) {
    await sleepResetCounter.increment()
}
try await Task.sleep(for: .milliseconds(10))
let firstSleep = powerState.suspend()
if firstSleep {
    await sleepDebouncer.cancel(through: powerState.generation)
    await sleepFallback.cancel()
    await sleepReset.cancel()
}
let duplicateSleep = powerState.suspend()
try require(firstSleep, "first sleep suspends automatic refresh")
try require(!duplicateSleep, "duplicate sleep is ignored")
try await Task.sleep(for: .milliseconds(100))
let sleepDebounceCount = await sleepDebounceCounter.value
let sleepFallbackCount = await sleepFallbackCounter.value
let sleepResetCount = await sleepResetCounter.value
try require(sleepDebounceCount == 0, "sleep cancels activity debounce")
try require(sleepFallbackCount == 1, "sleep cancels pending fallback")
try require(sleepResetCount == 0, "sleep cancels reset-boundary refresh")

let firstWake = powerState.resume()
if firstWake {
    await sleepFallback.start {
        await sleepFallbackCounter.increment()
    }
}
let duplicateWake = powerState.resume()
if duplicateWake {
    await sleepFallback.start {
        await sleepFallbackCounter.increment()
    }
}
try await Task.sleep(for: .milliseconds(10))
let wakeFallbackCount = await sleepFallbackCounter.value
try require(firstWake, "first wake resumes automatic refresh")
try require(!duplicateWake, "duplicate wake is ignored")
try require(wakeFallbackCount == 2, "first wake refreshes exactly once")
await sleepFallback.cancel()

let wakeHarness = CheckWakeRefreshHarness()
let inFlightRead = Task {
    await wakeHarness.refresh(intent: .automatic)
}
for _ in 0..<50 {
    if await wakeHarness.readCount == 1 {
        break
    }
    try await Task.sleep(for: .milliseconds(5))
}
let wakeHarnessStartedCount = await wakeHarness.readCount
try require(wakeHarnessStartedCount == 1, "wake harness starts initial read")
let wakeHarnessSlept = await wakeHarness.suspend()
let wakeHarnessFirstWake = await wakeHarness.resume()
let wakeHarnessDuplicateWake = await wakeHarness.resume()
try require(wakeHarnessSlept, "in-flight read can enter sleep")
try require(wakeHarnessFirstWake, "wake marks a refresh pending")
try require(!wakeHarnessDuplicateWake, "duplicate wake does not add pending work")
await wakeHarness.refresh(intent: .automatic)
await inFlightRead.value
let wakeHarnessFinalCount = await wakeHarness.readCount
try require(
    wakeHarnessFinalCount == 2,
    "wake pending survives in-flight guard and refreshes once"
)

let manualWakeHarness = CheckWakeRefreshHarness()
_ = await manualWakeHarness.suspend()
_ = await manualWakeHarness.resume()
await manualWakeHarness.refresh(intent: .manual)
let manualWakeReadCount = await manualWakeHarness.readCount
try require(
    manualWakeReadCount == 1,
    "manual read after wake consumes pending refresh"
)

let resetCounter = CheckSchedulerCounter()
let resetScheduler = ResetBoundaryRefreshScheduler(
    gracePeriod: 0,
    minimumDelay: .milliseconds(5)
)
let resetNow = Date()
let resetBoundary = resetNow.addingTimeInterval(0.04)
let resetSnapshot = QuotaSnapshot(
    schemaVersion: 1,
    capturedAt: resetNow,
    items: [
        QuotaItem(
            id: "reset.codex",
            shortName: "Codex",
            remainingPercent: 50,
            windowDurationMinutes: 300,
            resetsAt: resetBoundary,
            limitID: "codex",
            slot: "primary"
        ),
    ],
    resetCredits: ResetCreditSummary(availableCount: 0, earliestExpiry: nil)
)
await resetScheduler.schedule(
    snapshot: resetSnapshot,
    now: resetNow,
    nextFallbackAt: resetNow.addingTimeInterval(0.5)
) {
    await resetCounter.increment()
}
try await Task.sleep(for: .milliseconds(100))
let firstResetRefreshCount = await resetCounter.value
try require(firstResetRefreshCount == 1, "reset boundary refreshes before fallback")
await resetScheduler.schedule(
    snapshot: resetSnapshot,
    now: resetNow,
    nextFallbackAt: resetNow.addingTimeInterval(0.5)
) {
    await resetCounter.increment()
}
try await Task.sleep(for: .milliseconds(30))
let repeatedResetRefreshCount = await resetCounter.value
try require(repeatedResetRefreshCount == 1, "same reset boundary is attempted once")
await resetScheduler.cancel()

let fallbackWinsCounter = CheckSchedulerCounter()
let fallbackWinsScheduler = ResetBoundaryRefreshScheduler(
    gracePeriod: 0,
    minimumDelay: .milliseconds(50)
)
let fallbackWinsNow = Date()
let fallbackWinsSnapshot = QuotaSnapshot(
    schemaVersion: 1,
    capturedAt: fallbackWinsNow,
    items: [
        QuotaItem(
            id: "reset.fallback",
            shortName: "Codex",
            remainingPercent: 50,
            windowDurationMinutes: 300,
            resetsAt: fallbackWinsNow.addingTimeInterval(0.01),
            limitID: "codex",
            slot: "primary"
        ),
    ],
    resetCredits: ResetCreditSummary(availableCount: 0, earliestExpiry: nil)
)
await fallbackWinsScheduler.schedule(
    snapshot: fallbackWinsSnapshot,
    now: fallbackWinsNow,
    nextFallbackAt: fallbackWinsNow.addingTimeInterval(0.03)
) {
    await fallbackWinsCounter.increment()
}
try await Task.sleep(for: .milliseconds(80))
let fallbackWinsRefreshCount = await fallbackWinsCounter.value
try require(
    fallbackWinsRefreshCount == 0,
    "minimum delay does not push a reset read past fallback"
)

let graceBoundary = Date()
let graceCapturedAt = graceBoundary.addingTimeInterval(10)
let alreadyReadDuringGraceScheduler = ResetBoundaryRefreshScheduler()
await alreadyReadDuringGraceScheduler.schedule(
    snapshot: QuotaSnapshot(
        schemaVersion: 1,
        capturedAt: graceCapturedAt,
        items: [
            QuotaItem(
                id: "reset.already-read",
                shortName: "Codex",
                remainingPercent: 100,
                windowDurationMinutes: 300,
                resetsAt: graceBoundary,
                limitID: "codex",
                slot: "primary"
            ),
        ],
        resetCredits: ResetCreditSummary(availableCount: 0, earliestExpiry: nil)
    ),
    now: graceCapturedAt,
    nextFallbackAt: graceCapturedAt.addingTimeInterval(100)
) {
    await fallbackWinsCounter.increment()
}
let alreadyReadDuringGraceBoundary =
    await alreadyReadDuringGraceScheduler.scheduledBoundary
try require(
    alreadyReadDuringGraceBoundary == nil,
    "successful read after reset skips grace-period refresh"
)

try require(
    CodexQuotaLifecyclePolicy.actions(
        for: .bootstrap(codexRunning: true, suppressed: false)
    ) == [.launchQuota],
    "running Codex launches quota"
)
try require(
    CodexQuotaLifecyclePolicy.actions(
        for: .bootstrap(codexRunning: true, suppressed: true)
    ).isEmpty,
    "manual suppression is honored"
)
try require(
    CodexQuotaLifecyclePolicy.actions(for: .codexLaunched)
        == [.clearSuppression, .launchQuota],
    "new Codex launch clears suppression"
)
try require(
    CodexQuotaLifecyclePolicy.actions(
        for: .codexTerminated(lastInstance: true)
    ) == [.terminateQuota, .clearSuppression],
    "last Codex termination closes quota"
)

let lifecycleDirectory = FileManager.default.temporaryDirectory
    .appending(path: "codex-quota-lifecycle-check-\(UUID().uuidString)")
let lifecycleStore = LifecycleSuppressionStore(directoryURL: lifecycleDirectory)
try lifecycleStore.markSuppressed()
try require(lifecycleStore.isSuppressed, "suppression marker write")
try lifecycleStore.clear()
try require(!lifecycleStore.isSuppressed, "suppression marker clear")

let activityDirectory = FileManager.default.temporaryDirectory
    .appending(path: "codex-quota-activity-check-\(UUID().uuidString)")
try FileManager.default.createDirectory(
    at: activityDirectory,
    withIntermediateDirectories: true
)
let activityCounter = CheckSchedulerCounter()
let activityMonitor = CodexSessionActivityMonitor(directoryURL: activityDirectory)
await activityMonitor.start {
    await activityCounter.increment()
}
try Data("activity".utf8).write(
    to: activityDirectory.appending(path: "rollout.jsonl")
)
for _ in 0..<30 {
    if await activityCounter.value > 0 {
        break
    }
    try await Task.sleep(for: .milliseconds(100))
}
let observedActivityCount = await activityCounter.value
try require(observedActivityCount > 0, "session activity event")
try await Task.sleep(for: .milliseconds(250))
await activityMonitor.stop()
let stoppedActivityCount = await activityCounter.value
try Data("stopped".utf8).write(
    to: activityDirectory.appending(path: "stopped.jsonl")
)
try await Task.sleep(for: .milliseconds(500))
let finalActivityCount = await activityCounter.value
try require(
    finalActivityCount == stoppedActivityCount,
    "stopped activity monitor stays stopped"
)
try? FileManager.default.removeItem(at: activityDirectory)
try? FileManager.default.removeItem(at: lifecycleDirectory)

// Antigravity quota core verification
let antigravityFixtureURL = sourceDirectory
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "Fixtures/antigravity/usage-sample.json")
let antigravityResponse = try decoder.decode(
    AntigravityUsageResponse.self,
    from: Data(contentsOf: antigravityFixtureURL)
)
let antigravitySnapshot = AntigravityQuotaProjection.project(
    antigravityResponse,
    capturedAt: Date(timeIntervalSince1970: 1_796_800_000)
)
try require(antigravitySnapshot.primaryGroup?.displayName == "Gemini", "antigravity primary Gemini pool")
try require(antigravitySnapshot.primaryMinimumBucket?.id == "gemini-5h", "antigravity tightest primary bucket")
try require(antigravitySnapshot.primaryMinimumBucket?.remainingPercent == 67, "antigravity rounded primary percent")
try require(antigravitySnapshot.secondaryGroups.map(\.displayName) == ["Claude & GPT"], "antigravity secondary pool")
try require(
    antigravitySnapshot.secondaryGroups.first?.orderedBuckets.allSatisfy { $0.resetsAt == nil } == true,
    "antigravity epoch sentinel filtered"
)
try require(
    QuotaProviderPresentationPolicy.initialSelectedProvider(
        saved: .codex,
        codexRunning: false,
        antigravityRunning: true
    ) == .antigravity,
    "initial selection follows sole running Antigravity"
)
try require(
    QuotaProviderPresentationPolicy.resolvedSingleSlotProvider(
        selected: .codex,
        codexRunning: false,
        antigravityRunning: true
    ) == .codex,
    "single-slot menu bar stays synchronized with explicit panel selection"
)
try require(
    QuotaProviderPresentationPolicy.providerAfterAppTermination(
        current: .codex,
        codexRunning: false,
        antigravityRunning: true
    ) == .antigravity,
    "terminating selected Codex falls back to running Antigravity"
)
try require(
    QuotaProviderPresentationPolicy.showsCodexSlot(
        showsMenuBar: true,
        displayMode: .dualSlot,
        codexRunning: false,
        antigravityRunning: true
    ) == false
        && QuotaProviderPresentationPolicy.showsAntigravitySlot(
            showsMenuBar: true,
            displayMode: .dualSlot,
            antigravityRunning: true
        ) == true,
    "dual-slot shows only running providers"
)

let antigravityStoreDir = FileManager.default.temporaryDirectory
    .appending(path: "antigravity-quota-check-\(UUID().uuidString)", directoryHint: .isDirectory)
let antigravityStore = FileAntigravitySnapshotStore(directoryURL: antigravityStoreDir)
let antigravityState = AntigravityStoreState(
    snapshot: antigravitySnapshot,
    failure: AntigravityRefreshFailure(category: .timedOut, recordedAt: .distantPast)
)
try await antigravityStore.saveState(antigravityState)
let reloadedAntigravityState = try await antigravityStore.loadState()
try require(reloadedAntigravityState == antigravityState, "antigravity state round trip")
try? FileManager.default.removeItem(at: antigravityStoreDir)

print("CODEX_QUOTA_CORE_CHECK_PASS")

actor CheckMemoryStore: SnapshotPersisting {
    var state: QuotaStoreState

    var snapshot: QuotaSnapshot? { state.snapshot }
    var failure: RefreshFailure? { state.failure }

    init(snapshot: QuotaSnapshot? = nil) {
        state = QuotaStoreState(snapshot: snapshot, failure: nil)
    }

    func loadState() async throws -> QuotaStoreState { state }
    func saveState(_ state: QuotaStoreState) async throws { self.state = state }
}

struct CheckFailingReader: QuotaReading {
    func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        throw QuotaReadError.connectionClosed
    }
}

actor CheckCountingReader: QuotaReading {
    private(set) var readCount = 0
    let response: GetAccountRateLimitsResponse

    init(response: GetAccountRateLimitsResponse) {
        self.response = response
    }

    func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        readCount += 1
        try await Task.sleep(for: .milliseconds(50))
        return response
    }
}

actor CheckSchedulerCounter {
    private(set) var value = 0

    func increment() {
        value += 1
    }
}

actor CheckDateRecorder {
    private(set) var first: Date?

    func record(_ date: Date?) {
        if first == nil {
            first = date
        }
    }
}

actor CheckWakeRefreshHarness {
    private var powerState = AutomaticRefreshPowerState()
    private var isRefreshing = false
    private(set) var readCount = 0

    func suspend() -> Bool {
        powerState.suspend()
    }

    func resume() -> Bool {
        powerState.resume()
    }

    func refresh(intent: CheckWakeRefreshIntent) async {
        guard !powerState.isSuspended, !isRefreshing else { return }
        powerState.refreshDidStart()
        isRefreshing = true
        readCount += 1
        try? await Task.sleep(for: .milliseconds(60))
        isRefreshing = false
        if powerState.wakeRefreshPending {
            await refresh(intent: .automatic)
        }
    }
}

enum CheckWakeRefreshIntent {
    case automatic
    case manual
}
