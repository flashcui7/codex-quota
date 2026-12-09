import Foundation

public struct QuotaSnapshot: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let capturedAt: Date
    public let items: [QuotaItem]
    public let resetCredits: ResetCreditSummary

    public init(
        schemaVersion: Int,
        capturedAt: Date,
        items: [QuotaItem],
        resetCredits: ResetCreditSummary
    ) {
        self.schemaVersion = schemaVersion
        self.capturedAt = capturedAt
        self.items = items
        self.resetCredits = resetCredits
    }

    public var minimum: QuotaItem? {
        items.min {
            if $0.remainingPercent != $1.remainingPercent {
                return $0.remainingPercent < $1.remainingPercent
            }
            return QuotaItem.stableOrder($0, $1)
        }
    }

    public var menuItems: [QuotaItem] {
        items
            .filter { $0.shortName == "Codex" }
            .min {
                if $0.remainingPercent != $1.remainingPercent {
                    return $0.remainingPercent < $1.remainingPercent
                }
                return QuotaItem.stableOrder($0, $1)
            }
            .map { [$0] } ?? []
    }

    public var menuMinimum: QuotaItem? {
        menuItems.first
    }
}

public struct QuotaItem: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let shortName: String
    public let remainingPercent: Int
    public let windowDurationMinutes: Int?
    public let resetsAt: Date?
    public let limitID: String
    public let slot: String

    public init(
        id: String,
        shortName: String,
        remainingPercent: Int,
        windowDurationMinutes: Int?,
        resetsAt: Date?,
        limitID: String,
        slot: String
    ) {
        self.id = id
        self.shortName = shortName
        self.remainingPercent = remainingPercent
        self.windowDurationMinutes = windowDurationMinutes
        self.resetsAt = resetsAt
        self.limitID = limitID
        self.slot = slot
    }

    static func stableOrder(_ lhs: QuotaItem, _ rhs: QuotaItem) -> Bool {
        let leftKey = (productRank(lhs.limitID, lhs.shortName), slotRank(lhs.slot), lhs.id)
        let rightKey = (productRank(rhs.limitID, rhs.shortName), slotRank(rhs.slot), rhs.id)
        return leftKey < rightKey
    }

    private static func productRank(_ limitID: String, _ name: String) -> Int {
        let identity = "\(limitID) \(name)".lowercased()
        if identity.contains("spark") { return 1 }
        if identity.contains("codex") { return 0 }
        return 2
    }

    private static func slotRank(_ slot: String) -> Int {
        slot == "primary" ? 0 : 1
    }

    public func upcomingReset(at referenceDate: Date) -> Date? {
        guard let resetsAt, resetsAt > referenceDate else {
            return nil
        }
        return resetsAt
    }
}

public struct ResetCreditSummary: Codable, Equatable, Sendable {
    public let availableCount: Int
    public let earliestExpiry: Date?
    /// One entry per available credit; a nil entry means its expiry was not provided.
    /// A nil list also keeps older cached snapshots readable without inventing details.
    public let availableCreditExpiries: [Date?]?

    public init(
        availableCount: Int,
        earliestExpiry: Date?,
        availableCreditExpiries: [Date?]? = nil
    ) {
        self.availableCount = availableCount
        self.earliestExpiry = earliestExpiry
        self.availableCreditExpiries = availableCreditExpiries
    }
}
