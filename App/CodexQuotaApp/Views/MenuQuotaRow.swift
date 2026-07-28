import CodexQuotaCore
import SwiftUI

struct MenuQuotaRow: View {
    let name: String
    let item: QuotaItem?

    var body: some View {
        HStack(spacing: 12) {
            quotaIcon

            Text(name)

            Spacer(minLength: 12)

            if let item {
                Text(
                    Double(item.remainingPercent) / 100,
                    format: .percent.precision(.fractionLength(0))
                )
                .monospacedDigit()
                .privacySensitive()
            } else {
                Text(verbatim: "—")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 15, weight: .regular))
        .frame(height: 54)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(name) 剩余额度"))
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var quotaIcon: some View {
        if name == "Codex" {
            CodexBrandIcon(size: 22)
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        }
    }

    private var accessibilityValue: String {
        guard let item else {
            return String(localized: "暂不可用")
        }
        let window = String(
            localized: QuotaWindowLabel.short(durationMinutes: item.windowDurationMinutes)
        )
        let percentage = (Double(item.remainingPercent) / 100).formatted(
            .percent.precision(.fractionLength(0))
        )
        guard let reset = item.upcomingReset(at: Date()) else {
            return String(localized: "\(window)，剩余 \(percentage)")
        }
        let resetText = reset.formatted(.dateTime.month().day().hour().minute())
        return String(localized: "\(window)，剩余 \(percentage)，下次重置 \(resetText)")
    }
}
