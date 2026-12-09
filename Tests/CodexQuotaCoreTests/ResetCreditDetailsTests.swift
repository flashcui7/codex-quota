import Foundation
import Testing
@testable import CodexQuotaCore

@Suite("Reset-credit expiry details")
struct ResetCreditDetailsTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Groups exact instants and sorts batches without changing the official count")
    func groupsAndSorts() {
        let first = now.addingTimeInterval(60)
        let later = now.addingTimeInterval(61)
        let summary = makeSummary(count: 3, dates: [later, first, later])

        let details = ResetCreditDetails(summary: summary, at: now)

        #expect(details == .ready(batches: [
            ResetCreditBatch(count: 1, expiresAt: first),
            ResetCreditBatch(count: 2, expiresAt: later),
        ], unknownCount: 0))
        #expect(details.isExpandable)
        #expect(summary.availableCount == 3)
    }

    @Test("Missing records and null expiries remain unknown")
    func partialAndUnknown() {
        let expiry = now.addingTimeInterval(60)
        let partial = ResetCreditDetails(
            summary: makeSummary(count: 3, dates: [expiry, nil]), at: now
        )
        #expect(partial == .ready(
            batches: [ResetCreditBatch(count: 1, expiresAt: expiry)], unknownCount: 2
        ))
        #expect(partial.isExpandable)
        #expect(ResetCreditDetails(summary: makeSummary(count: 3, dates: nil), at: now) == .unknown)
        #expect(ResetCreditDetails(summary: makeSummary(count: 3, dates: [nil, nil]), at: now) == .unknown)
    }

    @Test("Distinct batches in the same minute get distinguishable date labels")
    func distinctDateLabels() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let first = try #require(calendar.date(from: DateComponents(
            year: 2027, month: 1, day: 15, hour: 8, minute: 30, second: 1
        )))
        let second = first.addingTimeInterval(1)
        let later = first.addingTimeInterval(120)
        let dates = [first, second, later]
        let labels = dates.map {
            ResetCreditDateText.format(
                $0, relativeTo: first, differentiatingFrom: dates,
                calendar: calendar, locale: Locale(identifier: "zh_CN")
            )
        }
        #expect(labels[0].contains("8:30:01"))
        #expect(labels[1].contains("8:30:02"))
        #expect(labels[2].contains("8:32"))
        #expect(!labels[2].contains("8:32:01"))

        let parts = dates.map {
            ResetCreditDateText.parts(
                $0, relativeTo: first, differentiatingFrom: dates,
                calendar: calendar, locale: Locale(identifier: "zh_CN")
            )
        }
        #expect(parts[0].time.contains("8:30:01"))
        #expect(parts[1].time.contains("8:30:02"))
        #expect(parts[2].time.contains("8:32"))
        #expect(!parts[2].time.contains("8:32:01"))
        #expect(parts.allSatisfy { !$0.date.contains("8:30") && !$0.date.contains("8:32") })
    }

    @Test("Zero and a fully visible single batch do not disclose empty content")
    func noEmptyDisclosure() {
        let empty = ResetCreditDetails(summary: makeSummary(count: 0, dates: []), at: now)
        let oneBatch = ResetCreditDetails(
            summary: makeSummary(count: 3, dates: Array(repeating: now.addingTimeInterval(60), count: 3)),
            at: now
        )
        #expect(empty == .none)
        #expect(!empty.isExpandable)
        #expect(!oneBatch.isExpandable)
    }

    @Test("Conflicting totals hide details instead of reconciling by invention")
    func conflictingCounts() {
        let summary = makeSummary(count: 1, dates: [now.addingTimeInterval(60), nil])
        #expect(ResetCreditDetails(summary: summary, at: now) == .needsRefresh)
        #expect(summary.availableCount == 1)
        #expect(ResetCreditDetails(
            summary: makeSummary(count: 0, dates: [now.addingTimeInterval(60)]), at: now
        ) == .needsRefresh)
    }

    @Test("At or after an expiry all cached details are withheld")
    func expiredCache() {
        for expiry in [now.addingTimeInterval(-1), now] {
            let summary = makeSummary(count: 2, dates: [expiry, now.addingTimeInterval(60)])
            #expect(ResetCreditDetails(summary: summary, at: now) == .needsRefresh)
            #expect(summary.availableCount == 2)
        }
    }

    @Test("Legacy cache retains count but never invents per-credit details")
    func legacyCache() throws {
        let oldJSON = Data("""
            {"availableCount":3,"earliestExpiry":1800000060000}
            """.utf8)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let summary = try decoder.decode(ResetCreditSummary.self, from: oldJSON)
        #expect(summary.availableCount == 3)
        #expect(summary.availableCreditExpiries == nil)
        #expect(ResetCreditDetails(summary: summary, at: now) == .unknown)
        #expect(ResetCreditDetails(summary: summary, at: now.addingTimeInterval(60)) == .needsRefresh)
    }

    @Test("Optional expiry entries survive a persisted round trip")
    func expiryRoundTrip() throws {
        let summary = makeSummary(count: 3, dates: [now.addingTimeInterval(60), nil])
        let data = try JSONEncoder().encode(summary)
        #expect(try JSONDecoder().decode(ResetCreditSummary.self, from: data) == summary)
    }

    @Test("Date text follows the chosen local time zone and shows a cross-year year")
    func localDateFormatting() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let current = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1)))
        let expiry = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 8, minute: 30)))
        let locale = Locale(identifier: "zh_CN")
        let crossYear = ResetCreditDateText.format(expiry, relativeTo: current, calendar: calendar, locale: locale)
        let sameYear = ResetCreditDateText.format(expiry, relativeTo: expiry, calendar: calendar, locale: locale)
        #expect(crossYear.contains("2027"))
        #expect(crossYear.contains("08:30") || crossYear.contains("8:30"))
        #expect(!sameYear.contains("2027"))

        let crossYearParts = ResetCreditDateText.parts(
            expiry, relativeTo: current, calendar: calendar, locale: locale
        )
        let sameYearParts = ResetCreditDateText.parts(
            expiry, relativeTo: expiry, calendar: calendar, locale: locale
        )
        #expect(crossYearParts.date.contains("2027"))
        #expect(crossYearParts.time.contains("08:30") || crossYearParts.time.contains("8:30"))
        #expect(!crossYearParts.date.contains("08:30") && !crossYearParts.date.contains("8:30"))
        #expect(!sameYearParts.date.contains("2027"))
    }

    private func makeSummary(count: Int, dates: [Date?]?) -> ResetCreditSummary {
        ResetCreditSummary(
            availableCount: count,
            earliestExpiry: dates?.compactMap { $0 }.min(),
            availableCreditExpiries: dates
        )
    }
}
