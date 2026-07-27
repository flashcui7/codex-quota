import Foundation

public enum PresentationAvailability: Equatable, Sendable {
    case loading
    case content
    case empty
    case unavailable
}

public enum PresentationFreshness: Equatable, Sendable {
    case neverUpdated
    case current(lastUpdate: Date)
    case cachedFailure(lastSuccess: Date)
}

public struct PresentationState: Equatable, Sendable {
    public let availability: PresentationAvailability
    public let minimumPercent: Int?
    public let freshness: PresentationFreshness
    public let recoveryCategory: RefreshFailureCategory?
    public let showsResetCredits: Bool

    public init(
        availability: PresentationAvailability,
        minimumPercent: Int?,
        freshness: PresentationFreshness,
        recoveryCategory: RefreshFailureCategory?,
        showsResetCredits: Bool
    ) {
        self.availability = availability
        self.minimumPercent = minimumPercent
        self.freshness = freshness
        self.recoveryCategory = recoveryCategory
        self.showsResetCredits = showsResetCredits
    }
}

public enum PresentationProjection {
    public static func make(
        snapshot: QuotaSnapshot?,
        failure: RefreshFailure?
    ) -> PresentationState {
        guard let snapshot else {
            return PresentationState(
                availability: failure == nil ? .loading : .unavailable,
                minimumPercent: nil,
                freshness: .neverUpdated,
                recoveryCategory: failure?.category,
                showsResetCredits: false
            )
        }

        let availability: PresentationAvailability = snapshot.menuItems.isEmpty ? .empty : .content
        let freshness: PresentationFreshness = failure == nil
            ? .current(lastUpdate: snapshot.capturedAt)
            : .cachedFailure(lastSuccess: snapshot.capturedAt)
        return PresentationState(
            availability: availability,
            minimumPercent: snapshot.menuMinimum?.remainingPercent,
            freshness: freshness,
            recoveryCategory: nil,
            showsResetCredits: !snapshot.menuItems.isEmpty || snapshot.resetCredits.availableCount > 0
        )
    }
}

public enum QuotaWindowLabel {
    public static func short(durationMinutes: Int?) -> LocalizedStringResource {
        switch durationMinutes {
        case 300: "5 小时"
        case 10_080: "每周"
        default: "当前"
        }
    }

    public static func remaining(durationMinutes: Int?) -> LocalizedStringResource {
        switch durationMinutes {
        case 300: "5 小时剩余"
        case 10_080: "本周剩余"
        default: "当前剩余"
        }
    }
}
