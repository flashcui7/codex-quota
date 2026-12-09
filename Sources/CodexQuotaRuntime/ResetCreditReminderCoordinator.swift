import CodexQuotaCore
import Foundation

public enum ResetCreditReminderAuthorization: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

public struct ResetCreditReminderStatus: Equatable, Sendable {
    public let isEnabled: Bool
    public let authorization: ResetCreditReminderAuthorization

    public init(isEnabled: Bool, authorization: ResetCreditReminderAuthorization) {
        self.isEnabled = isEnabled
        self.authorization = authorization
    }
}

public enum ResetCreditNotificationDelivery: Equatable, Sendable {
    case scheduled
    case immediateCatchUp
}

public struct ResetCreditNotificationRequest: Equatable, Sendable {
    public let reminder: ResetCreditReminder
    public let title: String
    public let body: String
    public let categoryIdentifier: String
    public let routingCategory: String
    public let delivery: ResetCreditNotificationDelivery

    public init(
        reminder: ResetCreditReminder,
        title: String,
        body: String,
        categoryIdentifier: String,
        routingCategory: String,
        delivery: ResetCreditNotificationDelivery = .scheduled
    ) {
        self.reminder = reminder
        self.title = title
        self.body = body
        self.categoryIdentifier = categoryIdentifier
        self.routingCategory = routingCategory
        self.delivery = delivery
    }
}

public protocol ResetCreditNotificationClient: Sendable {
    func authorizationStatus() async throws -> ResetCreditReminderAuthorization
    func requestAuthorization() async throws -> ResetCreditReminderAuthorization
    func pendingRequestIdentifiers() async throws -> [String]
    func deliveredRequestIdentifiers() async throws -> [String]
    func add(_ request: ResetCreditNotificationRequest) async throws
    func removePendingRequestIdentifiers(_ identifiers: [String]) async throws
    func removeDeliveredRequestIdentifiers(_ identifiers: [String]) async throws
}

public enum ResetCreditReminderCoordinatorError: Error, Equatable, Sendable {
    case unsupportedStateSchema
    case cleanupVerificationFailed
}

public actor ResetCreditReminderCoordinator {
    private static let stateFilename = "reset-credit-reminders.json"
    private static let categoryIdentifier = "codexquota.reset-credits"
    private static let routingCategory = "reset-credits"

    private let directoryURL: URL
    private let client: any ResetCreditNotificationClient
    private let calendar: Calendar
    private let locale: Locale
    private let now: @Sendable () -> Date
    private var operationActive = false
    private var operationWaiters: [CheckedContinuation<Void, Never>] = []

    public init(
        directoryURL: URL,
        client: any ResetCreditNotificationClient = SystemResetCreditNotifications()
    ) {
        self.directoryURL = directoryURL
        self.client = client
        self.calendar = .autoupdatingCurrent
        self.locale = .autoupdatingCurrent
        self.now = { Date() }
    }

    init(
        directoryURL: URL,
        client: any ResetCreditNotificationClient,
        calendar: Calendar,
        locale: Locale,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.directoryURL = directoryURL
        self.client = client
        self.calendar = calendar
        self.locale = locale
        self.now = now
    }

    public func status() async throws -> ResetCreditReminderStatus {
        await beginOperation()
        defer { endOperation() }

        var state = try loadState()
        let authorization = try await client.authorizationStatus()
        if authorization != .authorized {
            if state.isEnabled {
                state.isEnabled = false
                try saveState(state)
            }
            try await cancelAllOwnedRequests()
        }
        return ResetCreditReminderStatus(
            isEnabled: state.isEnabled && authorization == .authorized,
            authorization: authorization
        )
    }

    public func setEnabled(_ enabled: Bool) async throws -> ResetCreditReminderStatus {
        await beginOperation()
        defer { endOperation() }

        var state = try loadState()
        if !enabled {
            state.isEnabled = false
            try saveState(state)
            try await cancelAllOwnedRequests()
            let authorization = try await client.authorizationStatus()
            return ResetCreditReminderStatus(isEnabled: false, authorization: authorization)
        }

        var authorization = try await client.authorizationStatus()
        if authorization == .notDetermined {
            authorization = try await client.requestAuthorization()
        }
        guard authorization == .authorized else {
            if state.isEnabled {
                state.isEnabled = false
                try saveState(state)
            }
            try await cancelAllOwnedRequests()
            return ResetCreditReminderStatus(isEnabled: false, authorization: authorization)
        }

        state.isEnabled = true
        try saveState(state)
        return ResetCreditReminderStatus(isEnabled: true, authorization: authorization)
    }

    public func reconcile(
        snapshot: QuotaSnapshot?,
        failure: RefreshFailure?,
        at referenceDate: Date = Date()
    ) async throws {
        await beginOperation()
        defer { endOperation() }

        guard failure == nil, let snapshot else { return }
        var state = try loadState()
        let acceptedCountBeforePruning = state.accepted.count
        state.accepted.removeAll { $0.expiresAt <= referenceDate }
        var stateChanged = state.accepted.count != acceptedCountBeforePruning

        let authorization = try await client.authorizationStatus()
        guard state.isEnabled, authorization == .authorized else {
            if state.isEnabled {
                state.isEnabled = false
            }
            try saveState(state)
            try await cancelAllOwnedRequests()
            return
        }

        let details = ResetCreditDetails(summary: snapshot.resetCredits, at: referenceDate)
        let allKnownReminders = Self.allStageReminders(details: details)
        let validIdentifiers = Set(allKnownReminders.map(\.id))
        let expiries = allKnownReminders.map(\.expiresAt)
        var queues = try await queueIdentifiers()
        try await removeStaleRequests(from: queues, validIdentifiers: validIdentifiers)
        queues.pending.formIntersection(validIdentifiers)
        queues.delivered.formIntersection(validIdentifiers)

        for reminder in allKnownReminders
        where (queues.pending.contains(reminder.id) || queues.delivered.contains(reminder.id))
            && !state.accepted.contains(where: { $0.id == reminder.id }) {
            let request = notificationRequest(
                reminder: reminder,
                referenceDate: referenceDate,
                otherExpiries: expiries,
                delivery: .scheduled
            )
            state.accepted.append(AcceptedStage(reminder: reminder, body: request.body))
            stateChanged = true
        }
        if stateChanged {
            try saveState(state)
        }

        let acceptedIdentifiers = Set(state.accepted.map(\.id))
        let planned = ResetCreditReminderPlan.make(
            details: details,
            at: referenceDate,
            acceptedStageIdentifiers: acceptedIdentifiers
        )
        for reminder in planned {
            let record = state.accepted.first { $0.id == reminder.id }
            let nominalFireAt = reminder.expiresAt.addingTimeInterval(
                -TimeInterval(reminder.leadHours * 3_600)
            )
            let delivery: ResetCreditNotificationDelivery =
                record == nil && nominalFireAt <= referenceDate
                ? .immediateCatchUp
                : .scheduled
            let request = notificationRequest(
                reminder: reminder,
                referenceDate: referenceDate,
                otherExpiries: expiries,
                delivery: delivery
            )
            let alreadyDelivered = queues.delivered.contains(reminder.id)
            let pendingIsCurrent = queues.pending.contains(reminder.id)
                && record?.count == reminder.count
                && record?.body == request.body
            guard !alreadyDelivered, !pendingIsCurrent else { continue }

            let addTime = now()
            guard reminder.expiresAt > addTime else { continue }
            if delivery == .scheduled && nominalFireAt <= addTime { continue }
            try await client.add(request)
            let completionTime = now()
            if reminder.expiresAt <= completionTime
                || (delivery == .scheduled && nominalFireAt <= completionTime) {
                try await removeExpiredRequest(identifier: reminder.id)
                queues.pending.remove(reminder.id)
                queues.delivered.remove(reminder.id)
                continue
            }
            queues.pending.insert(reminder.id)
            state.accepted.removeAll { $0.id == reminder.id }
            state.accepted.append(AcceptedStage(reminder: reminder, body: request.body))
            try saveState(state)
        }

    }

    public func clearForUninstall() async throws {
        await beginOperation()
        defer { endOperation() }

        var state = try loadState()
        state.isEnabled = false
        try saveState(state)
        try await cancelAllOwnedRequests()
        let remaining = try await queueIdentifiers()
        guard remaining.pending.allSatisfy({ !Self.isOwned($0) }),
              remaining.delivered.allSatisfy({ !Self.isOwned($0) })
        else {
            throw ResetCreditReminderCoordinatorError.cleanupVerificationFailed
        }
        let url = stateURL
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func beginOperation() async {
        if !operationActive {
            operationActive = true
            return
        }
        await withCheckedContinuation { continuation in
            operationWaiters.append(continuation)
        }
    }

    private func endOperation() {
        guard !operationWaiters.isEmpty else {
            operationActive = false
            return
        }
        operationWaiters.removeFirst().resume()
    }

    private func notificationRequest(
        reminder: ResetCreditReminder,
        referenceDate: Date,
        otherExpiries: [Date],
        delivery: ResetCreditNotificationDelivery
    ) -> ResetCreditNotificationRequest {
        let date = ResetCreditDateText.format(
            reminder.expiresAt,
            relativeTo: referenceDate,
            differentiatingFrom: otherExpiries,
            calendar: calendar,
            locale: locale
        )
        return ResetCreditNotificationRequest(
            reminder: reminder,
            title: "重置券即将到期",
            body: "\(reminder.count) 张重置券将于 \(date) 到期。如已使用，请忽略。",
            categoryIdentifier: Self.categoryIdentifier,
            routingCategory: Self.routingCategory,
            delivery: delivery
        )
    }

    private func removeStaleRequests(
        from queues: QueueIdentifiers,
        validIdentifiers: Set<String>
    ) async throws {
        let pending = queues.pending.filter {
            Self.isOwned($0) && !validIdentifiers.contains($0)
        }
        let delivered = queues.delivered.filter {
            Self.isOwned($0) && !validIdentifiers.contains($0)
        }
        let identifiers = Set(pending).union(delivered).sorted()
        if !identifiers.isEmpty {
            try await client.removePendingRequestIdentifiers(identifiers)
            try await client.removeDeliveredRequestIdentifiers(identifiers)
        }
    }

    private func cancelAllOwnedRequests() async throws {
        let queues = try await queueIdentifiers()
        let identifiers = Set(queues.pending.filter(Self.isOwned))
            .union(queues.delivered.filter(Self.isOwned))
            .sorted()
        if !identifiers.isEmpty {
            try await client.removePendingRequestIdentifiers(identifiers)
            try await client.removeDeliveredRequestIdentifiers(identifiers)
        }
    }

    private func removeExpiredRequest(identifier: String) async throws {
        try await client.removePendingRequestIdentifiers([identifier])
        try await client.removeDeliveredRequestIdentifiers([identifier])
    }

    private func queueIdentifiers() async throws -> QueueIdentifiers {
        let pending = try await client.pendingRequestIdentifiers()
        let delivered = try await client.deliveredRequestIdentifiers()
        return QueueIdentifiers(pending: Set(pending), delivered: Set(delivered))
    }

    private static func allStageReminders(details: ResetCreditDetails) -> [ResetCreditReminder] {
        guard case .ready(let batches, _) = details else { return [] }
        return batches.flatMap { batch in
            [
                (72, TimeInterval(259_200)),
                (24, TimeInterval(86_400)),
            ].map { leadHours, interval in
                ResetCreditReminder(
                    id: ResetCreditReminder.identifier(
                        expiresAt: batch.expiresAt,
                        leadHours: leadHours
                    ),
                    count: batch.count,
                    expiresAt: batch.expiresAt,
                    fireAt: batch.expiresAt.addingTimeInterval(-interval),
                    leadHours: leadHours
                )
            }
        }
    }

    private static func isOwned(_ identifier: String) -> Bool {
        identifier.hasPrefix(ResetCreditReminder.identifierPrefix)
    }

    private var stateURL: URL {
        directoryURL.appending(path: Self.stateFilename)
    }

    private func loadState() throws -> ReminderState {
        guard FileManager.default.fileExists(atPath: stateURL.path) else {
            return ReminderState()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let state = try decoder.decode(ReminderState.self, from: Data(contentsOf: stateURL))
        guard state.schemaVersion == 1 else {
            throw ResetCreditReminderCoordinatorError.unsupportedStateSchema
        }
        return state
    }

    private func saveState(_ state: ReminderState) throws {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        var stable = state
        stable.accepted.sort {
            ($0.expiresAt, $0.leadHours, $0.id) < ($1.expiresAt, $1.leadHours, $1.id)
        }
        try encoder.encode(stable).write(to: stateURL, options: [.atomic])
    }
}

private struct QueueIdentifiers {
    var pending: Set<String>
    var delivered: Set<String>
}

private struct ReminderState: Codable {
    let schemaVersion: Int
    var isEnabled: Bool
    var accepted: [AcceptedStage]

    init(schemaVersion: Int = 1, isEnabled: Bool = false, accepted: [AcceptedStage] = []) {
        self.schemaVersion = schemaVersion
        self.isEnabled = isEnabled
        self.accepted = accepted
    }
}

private struct AcceptedStage: Codable {
    let id: String
    let count: Int
    let expiresAt: Date
    let leadHours: Int
    let body: String?

    init(reminder: ResetCreditReminder, body: String) {
        self.id = reminder.id
        self.count = reminder.count
        self.expiresAt = reminder.expiresAt
        self.leadHours = reminder.leadHours
        self.body = body
    }
}
