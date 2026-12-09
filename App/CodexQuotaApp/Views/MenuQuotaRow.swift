import CodexQuotaCore
import SwiftUI

struct MenuQuotaRow: View {
    let item: QuotaItem?

    var body: some View {
        HStack(spacing: 12) {
            GPTBrandIcon()

            Text("Codex")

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
        .foregroundStyle(.primary)
        .frame(height: 54)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Codex 剩余额度")
        .accessibilityValue(accessibilityValue)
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
