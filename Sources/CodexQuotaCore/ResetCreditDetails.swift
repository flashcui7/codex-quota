import Foundation

public struct ResetCreditBatch: Equatable, Sendable {
    public let count: Int
    public let expiresAt: Date

    public init(count: Int, expiresAt: Date) {
        self.count = count
        self.expiresAt = expiresAt
    }
}

public enum ResetCreditDetails: Equatable, Sendable {
    case none
    case ready(batches: [ResetCreditBatch], unknownCount: Int)
    case unknown
    case needsRefresh

    public init(summary: ResetCreditSummary, at referenceDate: Date) {
        let records = summary.availableCreditExpiries ?? []
        guard summary.availableCount >= 0, records.count <= summary.availableCount else {
            self = .needsRefresh
            return
        }
        guard summary.availableCount > 0 else {
            self = .none
            return
        }
        let dates = records.compactMap { $0 }
        guard !dates.contains(where: { $0 <= referenceDate }),
              summary.earliestExpiry.map({ $0 > referenceDate }) ?? true
        else {
            self = .needsRefresh
            return
        }
        guard !dates.isEmpty else {
            self = .unknown
            return
        }
        let batches = Dictionary(grouping: dates, by: { $0 })
            .map { ResetCreditBatch(count: $0.value.count, expiresAt: $0.key) }
            .sorted { $0.expiresAt < $1.expiresAt }
        self = .ready(batches: batches, unknownCount: summary.availableCount - dates.count)
    }

    public var isExpandable: Bool {
        guard case .ready(let batches, let unknownCount) = self else { return false }
        return batches.count > 1 || unknownCount > 0
    }
}

public enum ResetCreditDateText {
    public static func parts(
        _ date: Date,
        relativeTo referenceDate: Date,
        differentiatingFrom otherExpiries: [Date] = [],
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> ResetCreditDateParts {
        var dateStyle = Date.FormatStyle(
            locale: locale,
            calendar: calendar,
            timeZone: calendar.timeZone
        ).month().day()
        if calendar.component(.year, from: date) != calendar.component(.year, from: referenceDate) {
            dateStyle = dateStyle.year()
        }

        var timeStyle = Date.FormatStyle(
            locale: locale,
            calendar: calendar,
            timeZone: calendar.timeZone
        ).hour().minute()
        if otherExpiries.contains(where: {
            $0 != date && calendar.isDate($0, equalTo: date, toGranularity: .minute)
        }) {
            timeStyle = timeStyle.second()
        }

        return ResetCreditDateParts(
            date: date.formatted(dateStyle),
            time: date.formatted(timeStyle)
        )
    }

    public static func format(
        _ date: Date,
        relativeTo referenceDate: Date,
        differentiatingFrom otherExpiries: [Date] = [],
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        var style = Date.FormatStyle(
            locale: locale,
            calendar: calendar,
            timeZone: calendar.timeZone
        ).month().day().hour().minute()
        if calendar.component(.year, from: date) != calendar.component(.year, from: referenceDate) {
            style = style.year()
        }
        let minuteText = date.formatted(style)
        if otherExpiries.contains(where: { $0 != date && $0.formatted(style) == minuteText }) {
            style = style.second()
        }
        return date.formatted(style)
    }
}

public struct ResetCreditDateParts: Equatable, Sendable {
    public let date: String
    public let time: String

    public init(date: String, time: String) {
        self.date = date
        self.time = time
    }
}
