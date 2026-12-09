import Foundation
import Testing
import CodexQuotaCore
import CodexQuotaRuntime
@testable import CodexQuotaApp

@Suite("Quota inspection integration", .serialized)
@MainActor
struct AppModelInspectionTests {
    @Test("Delayed cold window attachment does not start a second read")
    func delayedColdAttachment() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let reader = InspectionCountingReader()
        let model = AppModel(
            directoryURL: directory,
            activation: QuotaAppActivation(backgroundLaunch: false, codexRunning: false, suppressed: false),
            quotaReader: reader,
            notificationClient: InspectionNotifications()
        )
        defer { model.prepareForTermination() }

        model.prepareOverview(focusResetCredits: false)
        await model.run()
        #expect(await reader.count == 1)
        await model.overviewDidOpen()
        await model.overviewDidOpen()
        await model.refresh(intent: .automatic)
        #expect(await reader.count == 1)
        #expect(!model.showsMenuBar)
    }

    @Test("A warm notification requests one read and preserves credit focus intent")
    func warmNotification() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let reader = InspectionCountingReader()
        let model = AppModel(
            directoryURL: directory,
            activation: QuotaAppActivation(backgroundLaunch: false, codexRunning: false, suppressed: true),
            quotaReader: reader,
            notificationClient: InspectionNotifications()
        )
        defer { model.prepareForTermination() }
        await model.run()

        model.prepareOverview(focusResetCredits: true)
        let request = try #require(model.creditFocusRequest)
        await model.overviewDidOpen()
        await model.overviewDidOpen()
        #expect(await reader.count == 2)
        #expect(model.creditFocusRequest == request)
        #expect(!model.showsMenuBar)
        model.consumeCreditFocus(request)
        #expect(model.creditFocusRequest == nil)
    }
}

private actor InspectionCountingReader: QuotaReading {
    private(set) var count = 0
    func readRateLimits() async throws -> GetAccountRateLimitsResponse {
        count += 1
        throw QuotaReadError.timedOut
    }
}

private struct InspectionNotifications: ResetCreditNotificationClient {
    func authorizationStatus() async throws -> ResetCreditReminderAuthorization { .notDetermined }
    func requestAuthorization() async throws -> ResetCreditReminderAuthorization {
        Issue.record("Inspection must not request notification permission")
        return .denied
    }
    func pendingRequestIdentifiers() async throws -> [String] { [] }
    func deliveredRequestIdentifiers() async throws -> [String] { [] }
    func add(_ request: ResetCreditNotificationRequest) async throws {
        Issue.record("Inspection with reminders off must not send notifications")
    }
    func removePendingRequestIdentifiers(_ identifiers: [String]) async throws {}
    func removeDeliveredRequestIdentifiers(_ identifiers: [String]) async throws {}
}
