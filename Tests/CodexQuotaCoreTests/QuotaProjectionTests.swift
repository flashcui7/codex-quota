import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Quota projection")
struct QuotaProjectionTests {
    @Test("Projects remaining values and stable product order")
    func projectsRemainingValuesAndStableOrder() throws {
        let response = try Fixture.decodeRateLimits("rate-limits-weekly-and-spark")
        let now = Date(timeIntervalSince1970: 1_784_724_400)

        let snapshot = QuotaProjection.project(response, capturedAt: now)

        #expect(snapshot.items.map(\.shortName) == ["Codex", "Spark"])
        #expect(snapshot.items.map(\.remainingPercent) == [90, 100])
        #expect(snapshot.minimum?.shortName == "Codex")
        #expect(snapshot.resetCredits.availableCount == 2)
        #expect(snapshot.resetCredits.earliestExpiry == Date(timeIntervalSince1970: 1_785_529_484))
    }

    @Test("Clamps percent and does not invent a missing window")
    func clampsPercentAndDoesNotInventMissingWindows() {
        let window = RateLimitWindow(
            usedPercent: 140,
            windowDurationMins: 10_080,
            resetsAt: 1_785_323_236
        )
        let rateLimit = RateLimitSnapshot(
            limitId: "codex",
            limitName: nil,
            primary: window,
            secondary: nil
        )
        let response = GetAccountRateLimitsResponse(
            rateLimits: rateLimit,
            rateLimitsByLimitId: ["codex": rateLimit],
            rateLimitResetCredits: nil
        )

        let snapshot = QuotaProjection.project(response, capturedAt: .distantPast)

        #expect(snapshot.items.count == 1)
        #expect(snapshot.items[0].remainingPercent == 0)
        #expect(snapshot.items.contains { $0.windowDurationMinutes == 300 } == false)
    }

    @Test("Successful response with no windows is valid empty content")
    func successfulEmptyResponse() throws {
        let response = try Fixture.decodeRateLimits("rate-limits-empty")

        let snapshot = QuotaProjection.project(response, capturedAt: .distantPast)

        #expect(snapshot.items.isEmpty)
        #expect(snapshot.minimum == nil)
        #expect(snapshot.resetCredits.availableCount == 0)
    }

    @Test("Ties choose Codex before Spark")
    func tiesUseStableProductOrder() {
        let window = RateLimitWindow(usedPercent: 55, windowDurationMins: 10_080, resetsAt: nil)
        let codex = RateLimitSnapshot(limitId: "codex", limitName: nil, primary: window, secondary: nil)
        let spark = RateLimitSnapshot(
            limitId: "codex_spark",
            limitName: "GPT-5.3-Codex-Spark",
            primary: window,
            secondary: nil
        )
        let response = GetAccountRateLimitsResponse(
            rateLimits: codex,
            rateLimitsByLimitId: ["codex_spark": spark, "codex": codex],
            rateLimitResetCredits: nil
        )

        let snapshot = QuotaProjection.project(response, capturedAt: .distantPast)

        #expect(snapshot.minimum?.shortName == "Codex")
    }

    @Test("Menu keeps one lowest quota slot for Codex and Spark")
    func menuKeepsOneLowestSlotPerProduct() {
        let snapshot = QuotaSnapshot(
            schemaVersion: 1,
            capturedAt: .distantPast,
            items: [
                menuItem(
                    id: "codex.primary",
                    name: "Codex",
                    percent: 92,
                    limitID: "codex",
                    slot: "primary"
                ),
                menuItem(
                    id: "codex.secondary",
                    name: "Codex",
                    percent: 84,
                    limitID: "codex",
                    slot: "secondary"
                ),
                menuItem(
                    id: "codex_spark.primary",
                    name: "Spark",
                    percent: 100,
                    limitID: "codex_spark",
                    slot: "primary"
                ),
                menuItem(
                    id: "future.primary",
                    name: "Future",
                    percent: 10,
                    limitID: "future",
                    slot: "primary"
                ),
            ],
            resetCredits: ResetCreditSummary(availableCount: 1, earliestExpiry: nil)
        )

        #expect(snapshot.menuItems.map(\.id) == ["codex.secondary", "codex_spark.primary"])
        #expect(snapshot.menuMinimum?.id == "codex.secondary")
    }

    @Test("Quota item exposes only future reset dates")
    func quotaItemExposesOnlyFutureResetDates() {
        let now = Date(timeIntervalSince1970: 1_000)
        let futureReset = now.addingTimeInterval(60)

        #expect(menuItem(resetsAt: futureReset).upcomingReset(at: now) == futureReset)
        #expect(menuItem(resetsAt: now.addingTimeInterval(-1)).upcomingReset(at: now) == nil)
        #expect(menuItem(resetsAt: nil).upcomingReset(at: now) == nil)
    }

    private func menuItem(
        id: String,
        name: String,
        percent: Int,
        limitID: String,
        slot: String
    ) -> QuotaItem {
        QuotaItem(
            id: id,
            shortName: name,
            remainingPercent: percent,
            windowDurationMinutes: 10_080,
            resetsAt: nil,
            limitID: limitID,
            slot: slot
        )
    }

    private func menuItem(resetsAt: Date?) -> QuotaItem {
        QuotaItem(
            id: "codex.primary",
            shortName: "Codex",
            remainingPercent: 50,
            windowDurationMinutes: 10_080,
            resetsAt: resetsAt,
            limitID: "codex",
            slot: "primary"
        )
    }
}

private enum Fixture {
    static func decodeRateLimits(_ name: String) throws -> GetAccountRateLimitsResponse {
        let testsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let fixtureURL = testsDirectory
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Fixtures/app-server/\(name).json")
        return try JSONDecoder().decode(
            GetAccountRateLimitsResponse.self,
            from: Data(contentsOf: fixtureURL)
        )
    }
}
