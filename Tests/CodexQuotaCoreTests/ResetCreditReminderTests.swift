import Foundation
import Testing
@testable import CodexQuotaCore
@testable import CodexQuotaRuntime

@Suite("Reset-credit expiry reminders")
struct ResetCreditReminderTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Schedules exact 72-hour and 24-hour stages")
    func exactStageTimes() {
        let expiry = now.addingTimeInterval(100 * 3_600)

        let reminders = ResetCreditReminderPlan.make(
            details: .ready(
                batches: [ResetCreditBatch(count: 2, expiresAt: expiry)],
                unknownCount: 0
            ),
            at: now,
            acceptedStageIdentifiers: []
        )

        #expect(reminders.map(\.leadHours) == [72, 24])
        #expect(reminders.map(\.fireAt) == [
            expiry.addingTimeInterval(-259_200),
            expiry.addingTimeInterval(-86_400),
        ])
        #expect(reminders.allSatisfy { $0.count == 2 && $0.expiresAt == expiry })
    }

    @Test("Uses only the latest elapsed stage for immediate catch-up at each boundary")
    func catchUpBoundaries() {
        let expiry = now.addingTimeInterval(100 * 3_600)

        let before72 = ResetCreditReminderPlan.make(
            details: details(expiry: expiry),
            at: expiry.addingTimeInterval(-259_200.5),
            acceptedStageIdentifiers: []
        )
        #expect(before72.map(\.leadHours) == [72, 24])
        #expect(before72[0].fireAt == expiry.addingTimeInterval(-259_200))

        let at72 = expiry.addingTimeInterval(-259_200)
        let remindersAt72 = ResetCreditReminderPlan.make(
            details: details(expiry: expiry), at: at72, acceptedStageIdentifiers: []
        )
        #expect(remindersAt72.map(\.leadHours) == [72, 24])
        #expect(remindersAt72[0].fireAt == at72)

        let between = expiry.addingTimeInterval(-48 * 3_600)
        let remindersBetween = ResetCreditReminderPlan.make(
            details: details(expiry: expiry), at: between, acceptedStageIdentifiers: []
        )
        #expect(remindersBetween.map(\.leadHours) == [72, 24])
        #expect(remindersBetween[0].fireAt == between)

        let at24 = expiry.addingTimeInterval(-86_400)
        let remindersAt24 = ResetCreditReminderPlan.make(
            details: details(expiry: expiry), at: at24, acceptedStageIdentifiers: []
        )
        #expect(remindersAt24.map(\.leadHours) == [24])
        #expect(remindersAt24[0].fireAt == at24)

        let inside24 = expiry.addingTimeInterval(-3_600)
        let remindersInside24 = ResetCreditReminderPlan.make(
            details: details(expiry: expiry), at: inside24, acceptedStageIdentifiers: []
        )
        #expect(remindersInside24.map(\.leadHours) == [24])
        #expect(remindersInside24[0].fireAt == inside24)
    }

    @Test("Never falls back to an older catch-up after the latest stage was accepted")
    func noOlderCatchUp() {
        let expiry = now.addingTimeInterval(20 * 3_600)
        let latestID = ResetCreditReminder.identifier(expiresAt: expiry, leadHours: 24)

        let reminders = ResetCreditReminderPlan.make(
            details: details(expiry: expiry),
            at: now,
            acceptedStageIdentifiers: [latestID]
        )

        #expect(reminders.isEmpty)
    }

    @Test("Identifier preserves sub-second expiry precision and stage")
    func fullPrecisionIdentifiers() {
        let first = Date(timeIntervalSince1970: 1_800_000_000.125)
        let second = Date(timeIntervalSince1970: 1_800_000_000.625)

        let first72 = ResetCreditReminder.identifier(expiresAt: first, leadHours: 72)
        let second72 = ResetCreditReminder.identifier(expiresAt: second, leadHours: 72)
        let first24 = ResetCreditReminder.identifier(expiresAt: first, leadHours: 24)

        #expect(first72.hasPrefix(ResetCreditReminder.identifierPrefix))
        #expect(first72 != second72)
        #expect(first72 != first24)
        #expect(first72.hasSuffix(".72"))
        #expect(first24.hasSuffix(".24"))
    }

    @Test("Ready data queues known batches while empty, unknown, and stale data cancel them")
    func dataMatrix() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        let known = now.addingTimeInterval(100 * 3_600)

        try await coordinator.reconcile(
            snapshot: snapshot(count: 3, dates: [known, known, nil]), failure: nil, at: now
        )
        #expect(await client.addedRequests().count == 2)
        #expect(await client.pendingOwnedIdentifiers().count == 2)

        for (index, summary) in [
            ResetCreditSummary(availableCount: 0, earliestExpiry: nil, availableCreditExpiries: []),
            ResetCreditSummary(availableCount: 2, earliestExpiry: known, availableCreditExpiries: nil),
            ResetCreditSummary(availableCount: 2, earliestExpiry: now, availableCreditExpiries: [now, known]),
        ].enumerated() {
            await client.addPendingExternally("codexquota.reset-credit.matrix.\(index)")
            try await coordinator.reconcile(
                snapshot: snapshot(summary: summary), failure: nil, at: now
            )
            #expect(await client.pendingOwnedIdentifiers().isEmpty)
        }
    }

    @Test("Refresh failure and nil snapshot make no queue or history mutations")
    func refreshFailureIsNoOp() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        let expiry = now.addingTimeInterval(100 * 3_600)
        try await coordinator.reconcile(snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now)
        let requestsBefore = await client.addedRequests()
        let stateBefore = try Data(contentsOf: reminderStateURL(directory))

        try await coordinator.reconcile(
            snapshot: snapshot(count: 0, dates: []),
            failure: RefreshFailure(category: .timedOut, recordedAt: now),
            at: now
        )
        try await coordinator.reconcile(snapshot: nil, failure: nil, at: now)

        #expect(await client.addedRequests() == requestsBefore)
        #expect(try Data(contentsOf: reminderStateURL(directory)) == stateBefore)
    }

    @Test("Restart and disable-reenable never resend an accepted elapsed stage")
    func restartAndReenableDeduplicate() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let expiry = now.addingTimeInterval(20 * 3_600)
        let first = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await first.setEnabled(true)
        try await first.reconcile(snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now)
        #expect(await client.addedRequests().count == 1)
        #expect(await client.addedRequests().first?.delivery == .immediateCatchUp)

        let restarted = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        try await restarted.reconcile(snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now)
        _ = try await restarted.setEnabled(false)
        _ = try await restarted.setEnabled(true)
        try await restarted.reconcile(snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now)

        #expect(await client.addedRequests().count == 1)
        #expect(await client.pendingOwnedIdentifiers().isEmpty)
    }

    @Test("A failed add remains retryable and is recorded only after success")
    func failedAddRetries() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        await client.failNextAdd()
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        let expiry = now.addingTimeInterval(20 * 3_600)

        await #expect(throws: FakeNotificationError.addFailed) {
            try await coordinator.reconcile(
                snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
            )
        }
        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
        )

        #expect(await client.addAttempts() == 2)
        #expect(await client.addedRequests().count == 1)
    }

    @Test("A future request is replaced with the same ID when its count changes")
    func replacesFutureCount() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        let expiry = now.addingTimeInterval(100 * 3_600)

        try await coordinator.reconcile(snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now)
        try await coordinator.reconcile(snapshot: snapshot(count: 2, dates: [expiry, expiry]), failure: nil, at: now)

        let requests = await client.addedRequests()
        #expect(requests.count == 4)
        #expect(requests[0].reminder.id == requests[2].reminder.id)
        #expect(requests[1].reminder.id == requests[3].reminder.id)
        #expect(requests[0].reminder.count == 1)
        #expect(requests[2].reminder.count == 2)
    }

    @Test("Cancellation removes stale pending and delivered owned requests only once")
    func ownedOnlyRemoval() async throws {
        let directory = temporaryDirectory()
        let validExpiry = now.addingTimeInterval(20 * 3_600)
        let validID = ResetCreditReminder.identifier(expiresAt: validExpiry, leadHours: 24)
        let client = FakeResetCreditNotificationClient(
            authorization: .authorized,
            pending: [validID, "codexquota.reset-credit.stale.72", "another-feature.pending"],
            delivered: [validID, "codexquota.reset-credit.stale.24", "another-feature.delivered"]
        )
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)

        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [validExpiry]), failure: nil, at: now
        )
        #expect(await client.pendingIdentifiers() == [validID, "another-feature.pending"])
        #expect(await client.deliveredIdentifiers() == [validID, "another-feature.delivered"])

        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [validExpiry]), failure: nil, at: now
        )
        #expect(await client.removedDeliveredBatches().count == 1)

        try await coordinator.reconcile(snapshot: snapshot(count: 0, dates: []), failure: nil, at: now)
        #expect(await client.pendingIdentifiers() == ["another-feature.pending"])
        #expect(await client.deliveredIdentifiers() == ["another-feature.delivered"])
    }

    @Test("Cancellation removes an owned request that delivers between queue read and removal")
    func cancellationClosesPendingToDeliveredRace() async throws {
        let directory = temporaryDirectory()
        let owned = "codexquota.reset-credit.racing.24"
        let client = FakeResetCreditNotificationClient(
            authorization: .authorized,
            pending: [owned, "other.pending"]
        )
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        await client.transitionPendingToDeliveredOnNextRemoval(owned)

        _ = try await coordinator.setEnabled(false)

        #expect(await client.pendingIdentifiers() == ["other.pending"])
        #expect(await client.deliveredIdentifiers().isEmpty)
    }

    @Test("Cancellation samples pending before delivered when a request moves between reads")
    func cancellationClosesQueueReadRace() async throws {
        let directory = temporaryDirectory()
        let owned = "codexquota.reset-credit.between-reads.72"
        let client = FakeResetCreditNotificationClient(
            authorization: .authorized,
            pending: [owned]
        )
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        await client.transitionPendingToDeliveredAfterPendingRead(owned)

        _ = try await coordinator.setEnabled(false)

        #expect(await client.pendingIdentifiers().isEmpty)
        #expect(await client.deliveredIdentifiers().isEmpty)
    }

    @Test("Permission is requested once, denial stays disabled, and revocation disables safely")
    func authorizationLifecycle() async throws {
        let deniedDirectory = temporaryDirectory()
        let deniedClient = FakeResetCreditNotificationClient(
            authorization: .notDetermined, requestedAuthorization: .denied
        )
        let denied = ResetCreditReminderCoordinator(directoryURL: deniedDirectory, client: deniedClient)
        #expect(try await denied.setEnabled(true) == ResetCreditReminderStatus(
            isEnabled: false, authorization: .denied
        ))
        #expect(try await denied.setEnabled(true) == ResetCreditReminderStatus(
            isEnabled: false, authorization: .denied
        ))
        #expect(await deniedClient.authorizationRequestCount() == 1)

        let revokedDirectory = temporaryDirectory()
        let revokedClient = FakeResetCreditNotificationClient(authorization: .authorized)
        let revoked = ResetCreditReminderCoordinator(directoryURL: revokedDirectory, client: revokedClient)
        _ = try await revoked.setEnabled(true)
        await revokedClient.setAuthorization(.denied)
        #expect(try await revoked.status() == ResetCreditReminderStatus(
            isEnabled: false, authorization: .denied
        ))
        #expect(try await revoked.status().isEnabled == false)
    }

    @Test("A concurrent disable waits for reconciliation and wins over its add")
    func concurrentDisableWins() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        await client.blockAdds()
        let expiry = now.addingTimeInterval(20 * 3_600)

        let reconciliation = Task {
            try await coordinator.reconcile(
                snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
            )
        }
        await client.waitUntilAddStarted()
        let disabling = Task { try await coordinator.setEnabled(false) }
        await client.releaseAdds()
        try await reconciliation.value
        let status = try await disabling.value

        #expect(!status.isEnabled)
        #expect(await client.pendingOwnedIdentifiers().isEmpty)
    }

    @Test("Uninstall cleanup verifies owned queues and removes only reminder state")
    func uninstallCleanup() async throws {
        let directory = temporaryDirectory()
        let unrelated = directory.appending(path: "keep-me.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: unrelated)
        let owned = "codexquota.reset-credit.stale.24"
        let client = FakeResetCreditNotificationClient(
            authorization: .authorized,
            pending: [owned, "other.pending"],
            delivered: [owned, "other.delivered"]
        )
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)

        try await coordinator.clearForUninstall()

        #expect(!FileManager.default.fileExists(atPath: reminderStateURL(directory).path))
        #expect(FileManager.default.fileExists(atPath: unrelated.path))
        #expect(await client.pendingIdentifiers() == ["other.pending"])
        #expect(await client.deliveredIdentifiers() == ["other.delivered"])
        #expect(await client.pendingReadCount() >= 2)
        #expect(await client.deliveredReadCount() >= 2)
    }

    @Test("Uninstall readback failure preserves state and reports cleanup failure")
    func uninstallReadbackFailure() async throws {
        let directory = temporaryDirectory()
        let owned = "codexquota.reset-credit.uninstall-stuck.24"
        let client = FakeResetCreditNotificationClient(
            authorization: .authorized,
            pending: [owned]
        )
        let coordinator = ResetCreditReminderCoordinator(directoryURL: directory, client: client)
        _ = try await coordinator.setEnabled(true)
        await client.ignoreRemovals()

        await #expect(throws: ResetCreditReminderCoordinatorError.cleanupVerificationFailed) {
            try await coordinator.clearForUninstall()
        }

        #expect(FileManager.default.fileExists(atPath: reminderStateURL(directory).path))
        #expect(await client.pendingIdentifiers() == [owned])
    }

    @Test("Notification content uses Chinese copy, local cross-year dates, and seconds only when needed")
    func notificationContent() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        let reference = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 12, day: 1, hour: 8
        )))
        let first = try #require(calendar.date(from: DateComponents(
            year: 2027, month: 1, day: 15, hour: 8, minute: 30, second: 1
        )))
        let second = first.addingTimeInterval(1)
        let coordinator = ResetCreditReminderCoordinator(
            directoryURL: directory,
            client: client,
            calendar: calendar,
            locale: Locale(identifier: "zh_CN")
        )
        _ = try await coordinator.setEnabled(true)

        try await coordinator.reconcile(
            snapshot: snapshot(count: 2, dates: [first, second]), failure: nil, at: reference
        )

        let requests = await client.addedRequests()
        #expect(requests.count == 4)
        #expect(requests.allSatisfy { $0.title == "重置券即将到期" })
        #expect(requests.allSatisfy { $0.categoryIdentifier == "codexquota.reset-credits" })
        #expect(requests.allSatisfy { $0.routingCategory == "reset-credits" })
        #expect(requests[0].body.contains("1 张重置券将于"))
        #expect(requests[0].body.contains("2027"))
        #expect(requests[0].body.contains("8:30:01"))
        #expect(requests[2].body.contains("8:30:02"))
        #expect(requests.allSatisfy { $0.body.hasSuffix("到期。如已使用，请忽略。") })
    }

    @Test("Future requests are reformatted when the local time zone changes")
    func reformatsFutureRequestsAfterTimeZoneChange() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        var shanghai = Calendar(identifier: .gregorian)
        shanghai.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3_600))
        let expiry = now.addingTimeInterval(100 * 3_600)
        let first = ResetCreditReminderCoordinator(
            directoryURL: directory, client: client,
            calendar: utc, locale: Locale(identifier: "zh_CN")
        )
        _ = try await first.setEnabled(true)
        try await first.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
        )
        let utcBodies = await client.addedRequests().map(\.body)

        let afterTimeZoneChange = ResetCreditReminderCoordinator(
            directoryURL: directory, client: client,
            calendar: shanghai, locale: Locale(identifier: "zh_CN")
        )
        try await afterTimeZoneChange.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
        )

        let allBodies = await client.addedRequests().map(\.body)
        #expect(allBodies.count == 4)
        #expect(Array(allBodies.prefix(2)) == utcBodies)
        #expect(Array(allBodies.suffix(2)) != utcBodies)
    }

    @Test("Native trigger components pin the absolute fire instant to Gregorian UTC")
    func absoluteTriggerComponents() throws {
        let fireAt = Date(timeIntervalSince1970: 1_800_000_000.625)

        let components = SystemResetCreditNotifications.absoluteTriggerComponents(for: fireAt)

        #expect(components.calendar?.identifier == .gregorian)
        #expect(components.timeZone?.secondsFromGMT(for: fireAt) == 0)
        #expect(components.date == fireAt)
    }

    @Test("Native trigger selection never converts a missed scheduled request to immediate")
    func missedScheduledRequestIsNotImmediate() throws {
        let fireAt = now.addingTimeInterval(60)
        let reminder = ResetCreditReminder(
            id: "scheduled",
            count: 1,
            expiresAt: now.addingTimeInterval(3_600),
            fireAt: fireAt,
            leadHours: 72
        )
        let scheduled = ResetCreditNotificationRequest(
            reminder: reminder,
            title: "title",
            body: "body",
            categoryIdentifier: "category",
            routingCategory: "route",
            delivery: .scheduled
        )
        let catchUp = ResetCreditNotificationRequest(
            reminder: reminder,
            title: "title",
            body: "body",
            categoryIdentifier: "category",
            routingCategory: "route",
            delivery: .immediateCatchUp
        )

        #expect(throws: SystemResetCreditNotificationsError.missedScheduledFire) {
            try SystemResetCreditNotifications.triggerSelection(
                for: scheduled,
                at: fireAt.addingTimeInterval(1)
            )
        }
        #expect(try SystemResetCreditNotifications.triggerSelection(
            for: catchUp,
            at: fireAt.addingTimeInterval(1)
        ) == .immediate)
        guard case .calendar(let components) = try SystemResetCreditNotifications.triggerSelection(
            for: scheduled,
            at: fireAt.addingTimeInterval(-1)
        ) else {
            Issue.record("A future scheduled request must retain an absolute calendar trigger")
            return
        }
        #expect(components.date == fireAt)
    }

    @Test("An add delayed past expiry is removed and never accepted")
    func delayedAddPastExpiry() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let expiry = now.addingTimeInterval(100 * 3_600)
        let clock = LockedTestClock(now: expiry.addingTimeInterval(-1))
        let coordinator = ResetCreditReminderCoordinator(
            directoryURL: directory,
            client: client,
            calendar: .current,
            locale: .current,
            now: { clock.now() }
        )
        _ = try await coordinator.setEnabled(true)
        await client.blockAdds()

        let reconciliation = Task {
            try await coordinator.reconcile(
                snapshot: snapshot(count: 1, dates: [expiry]),
                failure: nil,
                at: expiry.addingTimeInterval(-20 * 3_600)
            )
        }
        await client.waitUntilAddStarted()
        clock.setNow(expiry)
        await client.releaseAdds()
        try await reconciliation.value

        #expect(await client.pendingOwnedIdentifiers().isEmpty)
        #expect(!String(decoding: try Data(contentsOf: reminderStateURL(directory)), as: UTF8.self)
            .contains(ResetCreditReminder.identifier(expiresAt: expiry, leadHours: 24)))
    }

    @Test("An accepted future stage is not re-added after its nominal trigger passes mid-reconcile")
    func acceptedStageCrossingTriggerIsNotDuplicated() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let expiry = now.addingTimeInterval(100 * 3_600)
        let trigger = expiry.addingTimeInterval(-72 * 3_600)
        let clock = LockedTestClock(now: now)
        let coordinator = ResetCreditReminderCoordinator(
            directoryURL: directory,
            client: client,
            calendar: .current,
            locale: .current,
            now: { clock.now() }
        )
        _ = try await coordinator.setEnabled(true)
        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
        )
        let stage72 = ResetCreditReminder.identifier(expiresAt: expiry, leadHours: 72)
        await client.removePendingExternally(stage72)
        clock.setNow(trigger.addingTimeInterval(1))

        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]),
            failure: nil,
            at: trigger.addingTimeInterval(-1)
        )

        #expect(await client.addedRequests().count == 2)
        #expect(!(await client.pendingIdentifiers()).contains(stage72))
    }

    @Test("A scheduled replacement crossing its trigger inside add is removed without immediate intent")
    func scheduledReplacementCrossingInsideAdd() async throws {
        let directory = temporaryDirectory()
        let client = FakeResetCreditNotificationClient(authorization: .authorized)
        let expiry = now.addingTimeInterval(100 * 3_600)
        let trigger = expiry.addingTimeInterval(-72 * 3_600)
        let clock = LockedTestClock(now: now)
        let coordinator = ResetCreditReminderCoordinator(
            directoryURL: directory,
            client: client,
            calendar: .current,
            locale: .current,
            now: { clock.now() }
        )
        _ = try await coordinator.setEnabled(true)
        try await coordinator.reconcile(
            snapshot: snapshot(count: 1, dates: [expiry]), failure: nil, at: now
        )
        let stage72 = ResetCreditReminder.identifier(expiresAt: expiry, leadHours: 72)
        let stage24 = ResetCreditReminder.identifier(expiresAt: expiry, leadHours: 24)
        await client.removePendingExternally(stage72)
        await client.movePendingToDeliveredExternally(stage24)
        clock.setNow(trigger.addingTimeInterval(-1))
        await client.blockAdds()

        let replacement = Task {
            try await coordinator.reconcile(
                snapshot: snapshot(count: 2, dates: [expiry, expiry]),
                failure: nil,
                at: trigger.addingTimeInterval(-1)
            )
        }
        await client.waitUntilAddStarted(attempt: 3)
        clock.setNow(trigger.addingTimeInterval(1))
        await client.releaseAdds()
        try await replacement.value

        let requests = await client.addedRequests()
        #expect(requests.count == 3)
        #expect(requests.last?.reminder.id == stage72)
        #expect(requests.last?.delivery == .scheduled)
        #expect(!(await client.pendingIdentifiers()).contains(stage72))
    }

    private func details(expiry: Date) -> ResetCreditDetails {
        .ready(batches: [ResetCreditBatch(count: 1, expiresAt: expiry)], unknownCount: 0)
    }

    private func snapshot(count: Int, dates: [Date?]) -> QuotaSnapshot {
        snapshot(summary: ResetCreditSummary(
            availableCount: count,
            earliestExpiry: dates.compactMap { $0 }.min(),
            availableCreditExpiries: dates
        ))
    }

    private func snapshot(summary: ResetCreditSummary) -> QuotaSnapshot {
        QuotaSnapshot(
            schemaVersion: 1,
            capturedAt: now,
            items: [],
            resetCredits: summary
        )
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
    }

    private func reminderStateURL(_ directory: URL) -> URL {
        directory.appending(path: "reset-credit-reminders.json")
    }
}

private enum FakeNotificationError: Error {
    case addFailed
}

private final class LockedTestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date

    init(now: Date) {
        value = now
    }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func setNow(_ date: Date) {
        lock.lock()
        value = date
        lock.unlock()
    }
}

private actor FakeResetCreditNotificationClient: ResetCreditNotificationClient {
    private var authorization: ResetCreditReminderAuthorization
    private let requestedAuthorization: ResetCreditReminderAuthorization
    private var pending: [String]
    private var delivered: [String]
    private var requests: [ResetCreditNotificationRequest] = []
    private var authorizationRequests = 0
    private var addAttemptCount = 0
    private var shouldFailNextAdd = false
    private var shouldBlockAdds = false
    private var addStarted = false
    private var addWaiters: [CheckedContinuation<Void, Never>] = []
    private var removedDelivered: [[String]] = []
    private var transitionOnRemoval: String?
    private var transitionAfterPendingRead: String?
    private var shouldIgnoreRemovals = false
    private var pendingReads = 0
    private var deliveredReads = 0

    init(
        authorization: ResetCreditReminderAuthorization,
        requestedAuthorization: ResetCreditReminderAuthorization = .authorized,
        pending: [String] = [],
        delivered: [String] = []
    ) {
        self.authorization = authorization
        self.requestedAuthorization = requestedAuthorization
        self.pending = pending
        self.delivered = delivered
    }

    func authorizationStatus() async throws -> ResetCreditReminderAuthorization {
        authorization
    }

    func requestAuthorization() async throws -> ResetCreditReminderAuthorization {
        authorizationRequests += 1
        authorization = requestedAuthorization
        return authorization
    }

    func pendingRequestIdentifiers() async throws -> [String] {
        pendingReads += 1
        let identifiers = pending
        if let transitionAfterPendingRead, pending.contains(transitionAfterPendingRead) {
            pending.removeAll { $0 == transitionAfterPendingRead }
            delivered.append(transitionAfterPendingRead)
            self.transitionAfterPendingRead = nil
        }
        return identifiers
    }

    func deliveredRequestIdentifiers() async throws -> [String] {
        deliveredReads += 1
        return delivered
    }

    func add(_ request: ResetCreditNotificationRequest) async throws {
        addAttemptCount += 1
        addStarted = true
        while shouldBlockAdds {
            await withCheckedContinuation { addWaiters.append($0) }
        }
        if shouldFailNextAdd {
            shouldFailNextAdd = false
            throw FakeNotificationError.addFailed
        }
        requests.append(request)
        if !pending.contains(request.reminder.id) {
            pending.append(request.reminder.id)
        }
    }

    func removePendingRequestIdentifiers(_ identifiers: [String]) async throws {
        if shouldIgnoreRemovals { return }
        if let transitionOnRemoval, identifiers.contains(transitionOnRemoval) {
            pending.removeAll { $0 == transitionOnRemoval }
            delivered.append(transitionOnRemoval)
            self.transitionOnRemoval = nil
        }
        pending.removeAll { identifiers.contains($0) }
    }

    func removeDeliveredRequestIdentifiers(_ identifiers: [String]) async throws {
        if shouldIgnoreRemovals { return }
        removedDelivered.append(identifiers)
        delivered.removeAll { identifiers.contains($0) }
    }

    func setAuthorization(_ value: ResetCreditReminderAuthorization) {
        authorization = value
    }

    func failNextAdd() {
        shouldFailNextAdd = true
    }

    func blockAdds() {
        shouldBlockAdds = true
    }

    func releaseAdds() {
        shouldBlockAdds = false
        let continuations = addWaiters
        addWaiters.removeAll()
        for continuation in continuations {
            continuation.resume()
        }
    }

    func removePendingExternally(_ identifier: String) {
        pending.removeAll { $0 == identifier }
    }

    func movePendingToDeliveredExternally(_ identifier: String) {
        pending.removeAll { $0 == identifier }
        if !delivered.contains(identifier) {
            delivered.append(identifier)
        }
    }

    func addPendingExternally(_ identifier: String) {
        pending.append(identifier)
    }

    func transitionPendingToDeliveredOnNextRemoval(_ identifier: String) {
        transitionOnRemoval = identifier
    }

    func transitionPendingToDeliveredAfterPendingRead(_ identifier: String) {
        transitionAfterPendingRead = identifier
    }

    func ignoreRemovals() {
        shouldIgnoreRemovals = true
    }

    func waitUntilAddStarted(attempt: Int = 1) async {
        while addAttemptCount < attempt {
            await Task.yield()
        }
    }

    func addedRequests() -> [ResetCreditNotificationRequest] { requests }
    func addAttempts() -> Int { addAttemptCount }
    func authorizationRequestCount() -> Int { authorizationRequests }
    func pendingIdentifiers() -> [String] { pending }
    func deliveredIdentifiers() -> [String] { delivered }
    func removedDeliveredBatches() -> [[String]] { removedDelivered }
    func pendingReadCount() -> Int { pendingReads }
    func deliveredReadCount() -> Int { deliveredReads }

    func pendingOwnedIdentifiers() -> [String] {
        pending.filter { $0.hasPrefix(ResetCreditReminder.identifierPrefix) }
    }
}
