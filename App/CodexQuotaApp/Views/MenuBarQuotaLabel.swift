import AppKit
import CodexQuotaCore
import SwiftUI

struct MenuBarQuotaLabel: View {
    let snapshot: QuotaSnapshot?
    let presentation: PresentationState

    private var minimum: QuotaItem? { snapshot?.menuMinimum }
    private var percent: Int? { minimum?.remainingPercent }

    var body: some View {
        let ring = QuotaRingGeometry.presentation(percent: percent)

        HStack(spacing: 4) {
            Image(nsImage: QuotaProgressRingImage.make(presentation: ring))
                .interpolation(.high)
                .accessibilityHidden(true)

            ZStack(alignment: .trailing) {
                Text(verbatim: "100%")
                    .hidden()
                Text(verbatim: ring.displayText)
            }
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
            .accessibilityHidden(true)
        }
        .privacySensitive(percent != nil)
        .accessibilityLabel("Codex 额度")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        switch presentation.availability {
        case .loading:
            return String(localized: "正在读取额度")
        case .unavailable:
            switch presentation.recoveryCategory {
            case .codexNotInstalled:
                return String(localized: "暂时无法读取额度，请先安装 Codex")
            case .timedOut:
                return String(localized: "暂时无法读取额度，Codex 响应较慢")
            case .unavailable, nil:
                return String(localized: "暂时无法读取额度")
            }
        case .empty:
            let emptyDescription = String(localized: "暂无 Codex 额度信息")
            if case .cachedFailure = presentation.freshness {
                return String(localized: "\(emptyDescription)，\(freshnessDescription)")
            }
            return emptyDescription
        case .content:
            break
        }

        if let percent {
            let percentage = (Double(percent) / 100).formatted(
                .percent.precision(.fractionLength(0))
            )
            return String(localized: "当前最低 \(percentage)，\(freshnessDescription)")
        }
        return String(localized: "暂不可用")
    }

    private var freshnessDescription: String {
        switch presentation.freshness {
        case .neverUpdated:
            String(localized: "尚未更新")
        case .current(let lastUpdate):
            String(
                localized: "上次更新于 \(lastUpdate.formatted(date: .abbreviated, time: .shortened))"
            )
        case .cachedFailure(let lastSuccess):
            String(
                localized: "数据可能已过期，上次成功更新于 \(lastSuccess.formatted(date: .abbreviated, time: .shortened))"
            )
        }
    }
}

private enum QuotaProgressRingImage {
    static func make(presentation: QuotaRingPresentation) -> NSImage {
        let side: CGFloat = 16
        let strokeWidth: CGFloat = 1.5
        let size = NSSize(width: side, height: side)
        let image = NSImage(size: size, flipped: false) { bounds in
            let center = NSPoint(x: bounds.midX, y: bounds.midY)
            let radius = min(bounds.width, bounds.height) / 2 - 1.25

            let track = NSBezierPath(
                ovalIn: bounds.insetBy(dx: 1.25, dy: 1.25)
            )
            track.lineWidth = strokeWidth
            NSColor.black.withAlphaComponent(0.22).setStroke()
            track.stroke()

            if presentation.normalizedProgress > 0 {
                let capacity = NSBezierPath()
                capacity.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: 90,
                    endAngle: 90 - presentation.sweepDegrees,
                    clockwise: true
                )
                capacity.lineWidth = strokeWidth
                capacity.lineCapStyle = .round
                NSColor.black.setStroke()
                capacity.stroke()
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
