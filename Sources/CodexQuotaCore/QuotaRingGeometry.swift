public struct QuotaRingPresentation: Equatable, Sendable {
    public let normalizedProgress: Double
    public let sweepDegrees: Double
    public let displayText: String

    public init(
        normalizedProgress: Double,
        sweepDegrees: Double,
        displayText: String
    ) {
        self.normalizedProgress = normalizedProgress
        self.sweepDegrees = sweepDegrees
        self.displayText = displayText
    }
}

public enum QuotaRingGeometry {
    public static func presentation(percent: Int?) -> QuotaRingPresentation {
        guard let percent else {
            return QuotaRingPresentation(
                normalizedProgress: 0,
                sweepDegrees: 0,
                displayText: "–"
            )
        }

        let clamped = clampedPercent(percent)
        return QuotaRingPresentation(
            normalizedProgress: Double(clamped) / 100,
            sweepDegrees: Double(clamped * 36) / 10,
            displayText: "\(clamped)%"
        )
    }

    public static func normalizedProgress(percent: Int) -> Double {
        presentation(percent: percent).normalizedProgress
    }

    public static func sweepDegrees(percent: Int) -> Double {
        presentation(percent: percent).sweepDegrees
    }

    private static func clampedPercent(_ percent: Int) -> Int {
        min(max(percent, 0), 100)
    }
}
