import Foundation

public struct ResetCreditReminder: Codable, Equatable, Sendable {
    public static let identifierPrefix = "codexquota.reset-credit."

    public let id: String
    public let count: Int
    public let expiresAt: Date
    public let fireAt: Date
    public let leadHours: Int

    public init(id: String, count: Int, expiresAt: Date, fireAt: Date, leadHours: Int) {
        self.id = id
        self.count = count
        self.expiresAt = expiresAt
        self.fireAt = fireAt
        self.leadHours = leadHours
    }

    public static func identifier(expiresAt: Date, leadHours: Int) -> String {
        let precision = String(expiresAt.timeIntervalSince1970.bitPattern, radix: 16)
        return "\(identifierPrefix)\(precision).\(leadHours)"
    }
}

public enum ResetCreditReminderPlan {
    private static let stages: [(leadHours: Int, interval: TimeInterval)] = [
        (72, 259_200),
        (24, 86_400),
    ]

    public static func make(
        details: ResetCreditDetails,
        at referenceDate: Date,
        acceptedStageIdentifiers: Set<String>
    ) -> [ResetCreditReminder] {
        guard case .ready(let batches, _) = details else { return [] }

        return batches.flatMap { batch in
            reminders(
                for: batch,
                at: referenceDate,
                acceptedStageIdentifiers: acceptedStageIdentifiers
            )
        }
    }

    private static func reminders(
        for batch: ResetCreditBatch,
        at referenceDate: Date,
        acceptedStageIdentifiers: Set<String>
    ) -> [ResetCreditReminder] {
        guard batch.expiresAt > referenceDate else { return [] }

        let stageReminders = stages.map { stage in
            ResetCreditReminder(
                id: ResetCreditReminder.identifier(
                    expiresAt: batch.expiresAt,
                    leadHours: stage.leadHours
                ),
                count: batch.count,
                expiresAt: batch.expiresAt,
                fireAt: batch.expiresAt.addingTimeInterval(-stage.interval),
                leadHours: stage.leadHours
            )
        }
        let future = stageReminders.filter { $0.fireAt > referenceDate }
        guard let latestElapsed = stageReminders.last(where: { $0.fireAt <= referenceDate }),
              !acceptedStageIdentifiers.contains(latestElapsed.id)
        else {
            return future
        }
        let catchUp = ResetCreditReminder(
            id: latestElapsed.id,
            count: latestElapsed.count,
            expiresAt: latestElapsed.expiresAt,
            fireAt: referenceDate,
            leadHours: latestElapsed.leadHours
        )
        return [catchUp] + future
    }
}
