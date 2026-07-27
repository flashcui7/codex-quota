import Testing
@testable import CodexQuotaCore

@Suite("Quota ring geometry")
struct QuotaRingGeometryTests {
    @Test("Ring sweep stays numerically identical to the displayed percentage")
    func sweepMatchesPercentage() {
        #expect(QuotaRingGeometry.sweepDegrees(percent: 0) == 0)
        #expect(QuotaRingGeometry.sweepDegrees(percent: 25) == 90)
        #expect(QuotaRingGeometry.sweepDegrees(percent: 84) == 302.4)
        #expect(QuotaRingGeometry.sweepDegrees(percent: 100) == 360)
    }

    @Test("Out-of-range percentages are clamped")
    func clampsPercentages() {
        #expect(QuotaRingGeometry.normalizedProgress(percent: -10) == 0)
        #expect(QuotaRingGeometry.normalizedProgress(percent: 140) == 1)
    }

    @Test("One clamped value drives the ring and centered label")
    func presentationKeepsRingAndTextSynchronized() {
        #expect(QuotaRingGeometry.presentation(percent: nil).displayText == "–")
        #expect(
            QuotaRingGeometry.presentation(percent: 45)
                == QuotaRingPresentation(
                    normalizedProgress: 0.45,
                    sweepDegrees: 162,
                    displayText: "45%"
                )
        )
        #expect(QuotaRingGeometry.presentation(percent: 140).displayText == "100%")
    }
}
