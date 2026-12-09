import Foundation
import UserNotifications

public final class SystemResetCreditNotifications: ResetCreditNotificationClient, @unchecked Sendable {
    private let center: UNUserNotificationCenter

    public init() {
        center = .current()
    }

    init(center: UNUserNotificationCenter) {
        self.center = center
    }

    public func authorizationStatus() async throws -> ResetCreditReminderAuthorization {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return .notDetermined
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        @unknown default:
            return .denied
        }
    }

    public func requestAuthorization() async throws -> ResetCreditReminderAuthorization {
        _ = try await center.requestAuthorization(options: [.alert])
        return try await authorizationStatus()
    }

    public func pendingRequestIdentifiers() async throws -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    public func deliveredRequestIdentifiers() async throws -> [String] {
        await center.deliveredNotifications().map { $0.request.identifier }
    }

    public func add(_ request: ResetCreditNotificationRequest) async throws {
        let selection = try Self.triggerSelection(for: request, at: Date())
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.categoryIdentifier = request.categoryIdentifier
        content.userInfo = ["category": request.routingCategory]

        let trigger: UNNotificationTrigger?
        switch selection {
        case .immediate:
            trigger = nil
        case .calendar(let components):
            trigger = UNCalendarNotificationTrigger(
                dateMatching: components,
                repeats: false
            )
        }
        try await center.add(UNNotificationRequest(
            identifier: request.reminder.id,
            content: content,
            trigger: trigger
        ))
    }

    public func removePendingRequestIdentifiers(_ identifiers: [String]) async throws {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func removeDeliveredRequestIdentifiers(_ identifiers: [String]) async throws {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    static func absoluteTriggerComponents(for date: Date) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: date
        )
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        return components
    }

    static func triggerSelection(
        for request: ResetCreditNotificationRequest,
        at referenceDate: Date
    ) throws -> SystemResetCreditNotificationTrigger {
        guard request.reminder.expiresAt > referenceDate else {
            throw SystemResetCreditNotificationsError.expired
        }
        switch request.delivery {
        case .immediateCatchUp:
            return .immediate
        case .scheduled:
            guard request.reminder.fireAt > referenceDate else {
                throw SystemResetCreditNotificationsError.missedScheduledFire
            }
            return .calendar(absoluteTriggerComponents(for: request.reminder.fireAt))
        }
    }
}

enum SystemResetCreditNotificationTrigger: Equatable {
    case immediate
    case calendar(DateComponents)
}

enum SystemResetCreditNotificationsError: Error, Equatable {
    case expired
    case missedScheduledFire
}
