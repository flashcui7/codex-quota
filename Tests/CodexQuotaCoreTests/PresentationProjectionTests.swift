import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Presentation projection")
struct PresentationProjectionTests {
    @Test("Cached failure preserves the visible minimum and identifies the last success")
    func cachedFailurePreservesVisibleContent() {
        let snapshot = fixtureSnapshot(items: [fixtureItem(percent: 45)])
        let failure = RefreshFailure(category: .unavailable, recordedAt: .distantFuture)

        let state = PresentationProjection.make(snapshot: snapshot, failure: failure)

        #expect(state.availability == .content)
        #expect(state.minimumPercent == 45)
        #expect(state.freshness == .cachedFailure(lastSuccess: snapshot.capturedAt))
    }

    @Test("Successful empty snapshot is not a recovery failure")
    func successfulEmptyIsNeutral() {
        let snapshot = fixtureSnapshot(items: [])

        let state = PresentationProjection.make(snapshot: snapshot, failure: nil)

        #expect(state.availability == .empty)
        #expect(state.minimumPercent == nil)
        #expect(state.recoveryCategory == nil)
        #expect(state.showsResetCredits)
    }

    @Test("No snapshot with a failure exposes a recovery state")
    func unavailableWithoutCache() {
        let failure = RefreshFailure(category: .codexNotInstalled, recordedAt: .distantPast)

        let state = PresentationProjection.make(snapshot: nil, failure: failure)

        #expect(state.availability == .unavailable)
        #expect(state.recoveryCategory == .codexNotInstalled)
    }

    @Test("Quota windows use compact, unambiguous labels")
    func compactWindowLabels() {
        #expect(String(localized: QuotaWindowLabel.short(durationMinutes: 300)) == "5 小时")
        #expect(String(localized: QuotaWindowLabel.short(durationMinutes: 10_080)) == "每周")
        #expect(String(localized: QuotaWindowLabel.short(durationMinutes: nil)) == "当前")
        #expect(String(localized: QuotaWindowLabel.remaining(durationMinutes: 10_080)) == "本周剩余")
    }

    private func fixtureSnapshot(items: [QuotaItem]) -> QuotaSnapshot {
        QuotaSnapshot(
            schemaVersion: 1,
            capturedAt: Date(timeIntervalSince1970: 1_784_724_400),
            items: items,
            resetCredits: ResetCreditSummary(availableCount: 2, earliestExpiry: nil)
        )
    }

    private func fixtureItem(percent: Int) -> QuotaItem {
        QuotaItem(
            id: "codex.primary",
            shortName: "Codex",
            remainingPercent: percent,
            windowDurationMinutes: 10_080,
            resetsAt: nil,
            limitID: "codex",
            slot: "primary"
        )
    }
}
