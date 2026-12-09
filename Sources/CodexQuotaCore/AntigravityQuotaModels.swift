import Foundation

public struct AntigravityUsageResponse: Codable, Equatable, Sendable {
    public let status: String
    public let command: AntigravityUsageCommand?

    public init(status: String, command: AntigravityUsageCommand?) {
        self.status = status
        self.command = command
    }
}

public struct AntigravityUsageCommand: Codable, Equatable, Sendable {
    public let name: String?
    public let data: AntigravityUsageData?

    public init(name: String?, data: AntigravityUsageData?) {
        self.name = name
        self.data = data
    }
}

public struct AntigravityUsageData: Codable, Equatable, Sendable {
    public let description: String?
    public let groups: [AntigravityUsageGroupDTO]

    public init(description: String? = nil, groups: [AntigravityUsageGroupDTO]) {
        self.description = description
        self.groups = groups
    }
}

public struct AntigravityUsageGroupDTO: Codable, Equatable, Sendable {
    public let id: String?
    public let name: String
    public let description: String?
    public let buckets: [AntigravityUsageBucketDTO]

    public init(
        id: String? = nil,
        name: String,
        description: String? = nil,
        buckets: [AntigravityUsageBucketDTO]
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.buckets = buckets
    }
}

public struct AntigravityUsageBucketDTO: Codable, Equatable, Sendable {
    public let id: String
    public let name: String?
    public let description: String?
    public let window: String?
    public let remainingFraction: Double
    public let resetTime: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case window
        case remainingFraction = "remaining_fraction"
        case resetTime = "reset_time"
    }

    public init(
        id: String,
        name: String? = nil,
        description: String? = nil,
        window: String? = nil,
        remainingFraction: Double,
        resetTime: String? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.window = window
        self.remainingFraction = remainingFraction
        self.resetTime = resetTime
    }
}

public struct AntigravityQuotaBucket: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let windowKey: String
    public let windowDurationMinutes: Int?
    public let remainingPercent: Int
    public let resetsAt: Date?

    public init(
        id: String,
        windowKey: String,
        windowDurationMinutes: Int?,
        remainingPercent: Int,
        resetsAt: Date?
    ) {
        self.id = id
        self.windowKey = windowKey
        self.windowDurationMinutes = windowDurationMinutes
        self.remainingPercent = remainingPercent
        self.resetsAt = resetsAt
    }

    public func upcomingReset(at referenceDate: Date) -> Date? {
        guard let resetsAt, resetsAt > referenceDate else {
            return nil
        }
        return resetsAt
    }

    public var shortWindowLabel: String {
        switch windowDurationMinutes {
        case 300: "5 小时"
        case 10_080: "本周"
        default:
            windowKey.isEmpty ? "当前" : windowKey
        }
    }

    public var remainingWindowLabel: String {
        switch windowDurationMinutes {
        case 300: "5 小时剩余"
        case 10_080: "本周剩余"
        default: "当前剩余"
        }
    }

    static func tightestOrder(_ lhs: AntigravityQuotaBucket, _ rhs: AntigravityQuotaBucket) -> Bool {
        if lhs.remainingPercent != rhs.remainingPercent {
            return lhs.remainingPercent < rhs.remainingPercent
        }
        let leftDuration = lhs.windowDurationMinutes ?? Int.max
        let rightDuration = rhs.windowDurationMinutes ?? Int.max
        if leftDuration != rightDuration {
            return leftDuration < rightDuration
        }
        return lhs.id < rhs.id
    }

    static func displayOrder(_ lhs: AntigravityQuotaBucket, _ rhs: AntigravityQuotaBucket) -> Bool {
        let leftDuration = lhs.windowDurationMinutes ?? Int.max
        let rightDuration = rhs.windowDurationMinutes ?? Int.max
        if leftDuration != rightDuration {
            return leftDuration < rightDuration
        }
        return lhs.id < rhs.id
    }
}

public struct AntigravityModelGroup: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let rawName: String
    public let isPrimary: Bool
    public let buckets: [AntigravityQuotaBucket]

    public init(
        id: String,
        displayName: String,
        rawName: String,
        isPrimary: Bool,
        buckets: [AntigravityQuotaBucket]
    ) {
        self.id = id
        self.displayName = displayName
        self.rawName = rawName
        self.isPrimary = isPrimary
        self.buckets = buckets
    }

    public var tightestBucket: AntigravityQuotaBucket? {
        buckets.min(by: AntigravityQuotaBucket.tightestOrder)
    }

    public var orderedBuckets: [AntigravityQuotaBucket] {
        buckets.sorted(by: AntigravityQuotaBucket.displayOrder)
    }

    public var remainingPercent: Int? {
        tightestBucket?.remainingPercent
    }
}

public struct AntigravityQuotaSnapshot: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let capturedAt: Date
    public let groups: [AntigravityModelGroup]

    public init(
        schemaVersion: Int = 1,
        capturedAt: Date,
        groups: [AntigravityModelGroup]
    ) {
        self.schemaVersion = schemaVersion
        self.capturedAt = capturedAt
        self.groups = groups
    }

    public var primaryGroup: AntigravityModelGroup? {
        groups.first(where: \.isPrimary) ?? groups.first
    }

    public var secondaryGroups: [AntigravityModelGroup] {
        guard let primaryID = primaryGroup?.id else { return [] }
        return groups.filter { $0.id != primaryID }
    }

    public var primaryMinimumBucket: AntigravityQuotaBucket? {
        primaryGroup?.tightestBucket
    }

    public var visibleResetBoundaries: [Date] {
        (primaryGroup?.buckets ?? []).compactMap(\.resetsAt)
    }
}

public enum AntigravityQuotaProjection {
    public static func project(
        _ response: AntigravityUsageResponse,
        capturedAt: Date
    ) -> AntigravityQuotaSnapshot {
        let rawGroups = response.command?.data?.groups ?? []
        let primaryIndex = rawGroups.firstIndex(where: isGeminiGroup) ?? (rawGroups.isEmpty ? nil : 0)

        let projectedGroups: [AntigravityModelGroup] = rawGroups.enumerated().compactMap { index, group in
            let projectedBuckets = group.buckets.map { bucket in
                let clampedPercent = clampPercent(bucket.remainingFraction)
                let duration = durationMinutes(for: bucket)
                let resetDate = parseResetDate(bucket.resetTime)
                return AntigravityQuotaBucket(
                    id: bucket.id,
                    windowKey: bucket.window ?? bucket.name ?? bucket.id,
                    windowDurationMinutes: duration,
                    remainingPercent: clampedPercent,
                    resetsAt: resetDate
                )
            }
            guard !projectedBuckets.isEmpty else { return nil }
            let isPrimary = (index == primaryIndex)
            let groupID = group.id ?? "group-\(index)-\(group.name.lowercased())"
            return AntigravityModelGroup(
                id: groupID,
                displayName: shortDisplayName(for: group.name),
                rawName: group.name,
                isPrimary: isPrimary,
                buckets: projectedBuckets.sorted(by: AntigravityQuotaBucket.displayOrder)
            )
        }

        let orderedGroups = projectedGroups.sorted { lhs, rhs in
            if lhs.isPrimary != rhs.isPrimary {
                return lhs.isPrimary
            }
            return false
        }

        return AntigravityQuotaSnapshot(
            schemaVersion: 1,
            capturedAt: capturedAt,
            groups: orderedGroups
        )
    }

    private static func isGeminiGroup(_ group: AntigravityUsageGroupDTO) -> Bool {
        if group.name.localizedCaseInsensitiveContains("gemini") {
            return true
        }
        return group.buckets.contains { $0.id.lowercased().hasPrefix("gemini") }
    }

    private static func shortDisplayName(for rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        if lower == "gemini models" || lower.hasPrefix("gemini ") {
            return "Gemini"
        }
        if lower.contains("claude") && lower.contains("gpt") {
            return "Claude & GPT"
        }
        return trimmed.isEmpty ? "模型池" : trimmed
    }

    private static func clampPercent(_ remainingFraction: Double) -> Int {
        guard remainingFraction.isFinite else { return 0 }
        let rounded = Int((remainingFraction * 100).rounded())
        return min(max(rounded, 0), 100)
    }

    private static func durationMinutes(for bucket: AntigravityUsageBucketDTO) -> Int? {
        let key = (bucket.window ?? bucket.id).lowercased()
        if key == "5h" || key.contains("5h") || key.contains("five") {
            return 300
        }
        if key == "weekly" || key.contains("week") {
            return 10_080
        }
        return nil
    }

    private static func parseResetDate(_ value: String?) -> Date? {
        guard let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty
        else {
            return nil
        }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]

        guard let parsed = fractional.date(from: raw) ?? standard.date(from: raw) else {
            return nil
        }
        // Treat epoch sentinel timestamps (e.g. 1970-01-01T00:00:00Z) as unset.
        guard parsed.timeIntervalSince1970 > 86_400 else {
            return nil
        }
        return parsed
    }
}
