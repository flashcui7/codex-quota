import AppKit
import CodexQuotaCore
import SwiftUI

struct MenuBarQuotaLabel: View {
    let provider: QuotaProvider
    let codexSnapshot: QuotaSnapshot?
    let codexPresentation: PresentationState
    let antigravitySnapshot: AntigravityQuotaSnapshot?
    let antigravityPresentation: AntigravityPresentationState

    private var percent: Int? {
        switch provider {
        case .codex:
            codexSnapshot?.menuMinimum?.remainingPercent
        case .antigravity:
            antigravitySnapshot?.primaryMinimumBucket?.remainingPercent
        }
    }

    var body: some View {
        let ring = QuotaRingGeometry.presentation(percent: percent)

        HStack(spacing: 4) {
            Image(
                nsImage: QuotaMenuBarCompositeImage.make(
                    logo: ClientMenuBarLogoImage.sourceImage(for: provider),
                    presentation: ring
                )
            )
            .renderingMode(.original)
            .interpolation(.high)
            .accessibilityHidden(true)

            Text(verbatim: ring.displayText)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .accessibilityHidden(true)
        }
        .privacySensitive(percent != nil)
        .accessibilityLabel(provider.panelTitle)
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        switch provider {
        case .codex:
            return codexAccessibilityValue
        case .antigravity:
            return antigravityAccessibilityValue
        }
    }

    private var codexAccessibilityValue: String {
        switch codexPresentation.availability {
        case .loading:
            return String(localized: "正在读取额度")
        case .unavailable:
            switch codexPresentation.recoveryCategory {
            case .codexNotInstalled:
                return String(localized: "暂时无法读取额度，请先安装 Codex")
            case .timedOut:
                return String(localized: "暂时无法读取额度，Codex 响应较慢")
            case .unavailable, nil:
                return String(localized: "暂时无法读取额度")
            }
        case .empty:
            let emptyDescription = String(localized: "暂无 Codex 额度信息")
            if case .cachedFailure = codexPresentation.freshness {
                return String(localized: "\(emptyDescription)，\(freshnessDescription(codexPresentation.freshness))")
            }
            return emptyDescription
        case .content:
            break
        }

        if let percent {
            let percentage = (Double(percent) / 100).formatted(
                .percent.precision(.fractionLength(0))
            )
            return String(localized: "当前最低 \(percentage)，\(freshnessDescription(codexPresentation.freshness))")
        }
        return String(localized: "暂不可用")
    }

    private var antigravityAccessibilityValue: String {
        switch antigravityPresentation.availability {
        case .loading:
            return String(localized: "正在读取 Antigravity 额度")
        case .unavailable:
            switch antigravityPresentation.recoveryCategory {
            case .cliNotInstalled:
                return String(localized: "暂时无法读取额度，请先安装 Antigravity CLI（agy）")
            case .authenticationRequired:
                return String(localized: "暂时无法读取额度，请先登录 Antigravity")
            case .timedOut:
                return String(localized: "暂时无法读取额度，Antigravity 响应较慢")
            case .unavailable, nil:
                return String(localized: "暂时无法读取 Antigravity 额度")
            }
        case .empty:
            let emptyDescription = String(localized: "暂无 Antigravity 额度信息")
            if case .cachedFailure = antigravityPresentation.freshness {
                return String(localized: "\(emptyDescription)，\(freshnessDescription(antigravityPresentation.freshness))")
            }
            return emptyDescription
        case .content:
            break
        }

        if let percent {
            let percentage = (Double(percent) / 100).formatted(
                .percent.precision(.fractionLength(0))
            )
            return String(localized: "主力模型池剩余 \(percentage)，\(freshnessDescription(antigravityPresentation.freshness))")
        }
        return String(localized: "暂不可用")
    }

    private func freshnessDescription(_ freshness: PresentationFreshness) -> String {
        switch freshness {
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

private enum QuotaMenuBarCompositeImage {
    static func make(logo: NSImage?, presentation: QuotaRingPresentation) -> NSImage {
        let logoSide: CGFloat = 14
        let gap: CGFloat = 4
        let ringSide: CGFloat = 16
        let strokeWidth: CGFloat = 1.5
        let totalWidth: CGFloat = logo == nil ? ringSide : (logoSide + gap + ringSide)
        let size = NSSize(width: totalWidth, height: ringSide)

        let image = NSImage(size: size, flipped: false) { bounds in
            NSGraphicsContext.current?.imageInterpolation = .high

            let ringOriginX: CGFloat
            if let logo {
                let logoRect = NSRect(
                    x: 0,
                    y: (bounds.height - logoSide) / 2,
                    width: logoSide,
                    height: logoSide
                )
                logo.draw(
                    in: logoRect,
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 1.0
                )
                ringOriginX = logoSide + gap
            } else {
                ringOriginX = 0
            }

            let ringBounds = NSRect(x: ringOriginX, y: 0, width: ringSide, height: ringSide)
            let center = NSPoint(x: ringBounds.midX, y: ringBounds.midY)
            let radius = ringSide / 2 - 1.25

            let appearance = NSAppearance.currentDrawing()
            let isDark = appearance.bestMatch(from: [.darkAqua, .vibrantDark, .aqua, .vibrantLight])
                .map { $0 == .darkAqua || $0 == .vibrantDark } ?? false
            let foregroundColor: NSColor = isDark ? .white : .black

            let track = NSBezierPath(
                ovalIn: ringBounds.insetBy(dx: 1.25, dy: 1.25)
            )
            track.lineWidth = strokeWidth
            foregroundColor.withAlphaComponent(isDark ? 0.30 : 0.22).setStroke()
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
                foregroundColor.setStroke()
                capacity.stroke()
            }

            return true
        }
        image.isTemplate = false
        return image
    }
}
