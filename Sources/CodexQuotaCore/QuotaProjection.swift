import Foundation

public enum QuotaProjection {
    public static func project(
        _ response: GetAccountRateLimitsResponse,
        capturedAt: Date
    ) -> QuotaSnapshot {
        let snapshots: [String: RateLimitSnapshot]
        if let byLimitID = response.rateLimitsByLimitId, !byLimitID.isEmpty {
            snapshots = byLimitID
        } else {
            snapshots = [response.rateLimits.limitId ?? "codex": response.rateLimits]
        }

        let items = snapshots.flatMap { limitID, snapshot in
            [
                (slot: "primary", window: snapshot.primary),
                (slot: "secondary", window: snapshot.secondary),
            ].compactMap { entry -> QuotaItem? in
                guard let window = entry.window else { return nil }
                let remaining = min(max(100 - window.usedPercent, 0), 100)
                return QuotaItem(
                    id: "\(limitID).\(entry.slot)",
                    shortName: shortName(limitID: limitID, limitName: snapshot.limitName),
                    remainingPercent: remaining,
                    windowDurationMinutes: window.windowDurationMins,
                    resetsAt: window.resetsAt.map { Date(timeIntervalSince1970: TimeInterval($0)) },
                    limitID: limitID,
                    slot: entry.slot
                )
            }
        }.sorted(by: QuotaItem.stableOrder)

        return QuotaSnapshot(
            schemaVersion: 1,
            capturedAt: capturedAt,
            items: items,
            resetCredits: resetCredits(from: response.rateLimitResetCredits)
        )
    }

    private static func shortName(limitID: String, limitName: String?) -> String {
        let identity = "\(limitID) \(limitName ?? "")".lowercased()
        if identity.contains("spark") { return "Spark" }
        if identity.contains("codex") { return "Codex" }
        return limitName ?? limitID
    }

    private static func resetCredits(from source: RateLimitResetCredits?) -> ResetCreditSummary {
        guard let source else {
            return ResetCreditSummary(availableCount: 0, earliestExpiry: nil)
        }
        let expiries = source.credits?
            .filter { $0.status == "available" }
            .map { credit in
                credit.expiresAt.map { Date(timeIntervalSince1970: TimeInterval($0)) }
            }
        return ResetCreditSummary(
            availableCount: max(source.availableCount, 0),
            earliestExpiry: expiries?.compactMap { $0 }.min(),
            availableCreditExpiries: expiries
        )
    }
}
