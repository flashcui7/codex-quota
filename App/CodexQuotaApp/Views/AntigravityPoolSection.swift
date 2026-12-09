import CodexQuotaCore
import SwiftUI

struct AntigravityPoolSection: View {
    let group: AntigravityModelGroup
    private let alwaysExpanded: Bool
    @State private var isExpanded: Bool

    init(group: AntigravityModelGroup, alwaysExpanded: Bool = false) {
        self.group = group
        self.alwaysExpanded = alwaysExpanded
        _isExpanded = State(initialValue: alwaysExpanded)
    }

    private var visibleBuckets: [AntigravityQuotaBucket] {
        if alwaysExpanded || isExpanded {
            return group.orderedBuckets
        }
        if group.isPrimary {
            if let tightest = group.tightestBucket {
                return [tightest]
            }
            return []
        }
        return []
    }

    private var isExpandable: Bool {
        if alwaysExpanded { return false }
        if group.isPrimary {
            return group.orderedBuckets.count > 1
        }
        return !group.orderedBuckets.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isExpandable {
                Button {
                    isExpanded.toggle()
                } label: {
                    header(hasSubtitle: !visibleBuckets.isEmpty)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(group.displayName)
                .accessibilityValue(headerAccessibilityValue)
                .accessibilityHint(isExpanded ? "收起窗口明细" : "展开窗口明细")
            } else {
                header(hasSubtitle: !visibleBuckets.isEmpty)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(group.displayName)
                    .accessibilityValue(headerAccessibilityValue)
            }

            if !visibleBuckets.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(visibleBuckets) { bucket in
                        bucketRow(bucket)
                            .padding(.leading, 34)
                            .privacySensitive()
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .onAppear { isExpanded = alwaysExpanded }
        .onDisappear { isExpanded = alwaysExpanded }
    }

    private func header(hasSubtitle: Bool) -> some View {
        HStack(spacing: 12) {
            if group.isPrimary {
                AntigravityBrandIcon(size: 19)
                    .frame(width: 22, height: 22)
            } else {
                ModelPoolOutlineIcon()
            }

            HStack(spacing: 6) {
                Text(group.displayName)
                if isExpandable {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }

            Spacer(minLength: 12)

            if let percent = group.remainingPercent {
                Text(
                    Double(percent) / 100,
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
        .frame(height: hasSubtitle ? 36 : 54, alignment: hasSubtitle ? .bottom : .center)
        .contentShape(Rectangle())
    }

    private func bucketRow(_ bucket: AntigravityQuotaBucket) -> some View {
        let now = Date()
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(bucket.shortWindowLabel)
                .foregroundStyle(.secondary)
                .frame(width: 46, alignment: .leading)

            Text(
                Double(bucket.remainingPercent) / 100,
                format: .percent.precision(.fractionLength(0))
            )
            .foregroundStyle(.primary)
            .frame(width: 40, alignment: .leading)

            Spacer(minLength: 8)

            if let reset = bucket.upcomingReset(at: now) {
                Text("\(reset, format: .dateTime.month().day().hour().minute()) 重置")
                    .foregroundStyle(.secondary)
            } else {
                Text("未消耗")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 13, weight: .regular))
        .monospacedDigit()
        .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(bucketAccessibilityLabel(bucket, at: now))
    }

    private var headerAccessibilityValue: String {
        let percentText: String
        if let percent = group.remainingPercent {
            percentText = (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)))
        } else {
            percentText = "暂不可用"
        }
        guard isExpandable else { return percentText }
        return isExpanded ? "\(percentText)，已展开" : "\(percentText)，已收起"
    }

    private func bucketAccessibilityLabel(_ bucket: AntigravityQuotaBucket, at now: Date) -> String {
        let pct = (Double(bucket.remainingPercent) / 100).formatted(
            .percent.precision(.fractionLength(0))
        )
        if let reset = bucket.upcomingReset(at: now) {
            let resetText = reset.formatted(.dateTime.month().day().hour().minute())
            return "\(bucket.shortWindowLabel)，剩余 \(pct)，\(resetText) 重置"
        }
        return "\(bucket.shortWindowLabel)，剩余 \(pct)，未消耗"
    }
}

private struct ModelPoolOutlineIcon: View {
    var body: some View {
        Canvas { context, size in
            let topRect = CGRect(x: 4, y: 4.5, width: 14, height: 5.5)
            let bottomRect = CGRect(x: 4, y: 12, width: 14, height: 5.5)
            let topPath = Path(roundedRect: topRect, cornerRadius: 1.6)
            let bottomPath = Path(roundedRect: bottomRect, cornerRadius: 1.6)
            let style = StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)
            context.stroke(topPath, with: .foreground, style: style)
            context.stroke(bottomPath, with: .foreground, style: style)
        }
        .foregroundStyle(.primary)
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}
