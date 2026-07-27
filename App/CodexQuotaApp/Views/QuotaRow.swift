import CodexQuotaCore
import SwiftUI

struct QuotaRow: View {
    let item: QuotaItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                quotaIcon

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.shortName)
                    HStack(spacing: 4) {
                        Text(QuotaWindowLabel.short(durationMinutes: item.windowDurationMinutes))
                        if let reset = item.resetsAt {
                            Text(verbatim: "·")
                            Text(
                                "\(reset, format: .dateTime.weekday(.abbreviated).hour().minute()) 重置"
                            )
                                .privacySensitive()
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)
                Text(
                    Double(item.remainingPercent) / 100,
                    format: .percent.precision(.fractionLength(0))
                )
                    .monospacedDigit()
                    .privacySensitive()
            }

            Gauge(value: Double(item.remainingPercent), in: 0...100) {
                EmptyView()
            }
            .gaugeStyle(.linearCapacity)
            .privacySensitive()
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "\(item.shortName) 剩余额度"))
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var quotaIcon: some View {
        if item.shortName == "Codex" {
            CodexBrandIcon(size: 22)
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: 16, weight: .medium))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        }
    }

    private var accessibilityValue: String {
        let window = String(
            localized: QuotaWindowLabel.short(durationMinutes: item.windowDurationMinutes)
        )
        let percentage = (Double(item.remainingPercent) / 100).formatted(
            .percent.precision(.fractionLength(0))
        )
        guard let reset = item.resetsAt else {
            return String(localized: "\(window)，剩余 \(percentage)")
        }
        let resetText = reset.formatted(date: .abbreviated, time: .shortened)
        return String(localized: "\(window)，剩余 \(percentage)，\(resetText)重置")
    }
}
