import AppKit
import CodexQuotaCore
import SwiftUI

struct ResetCreditSection: View {
    let summary: ResetCreditSummary
    private let alwaysExpanded: Bool
    @State private var isExpanded = false

    init(summary: ResetCreditSummary, alwaysExpanded: Bool = false) {
        self.summary = summary
        self.alwaysExpanded = alwaysExpanded
        _isExpanded = State(initialValue: alwaysExpanded)
    }

    var body: some View {
        // Redraw at an expiry even if the panel stays open, without polling the server.
        TimelineView(.explicit(expiryBoundaries)) { _ in
            let now = Date()
            let details = ResetCreditDetails(summary: summary, at: now)
            let batches = formattedBatches(details, at: now)
            let columns = ExpiryColumns(batches: batches)
            let lines = detailLines(details, batches: batches)

            VStack(alignment: .leading, spacing: 0) {
                if details.isExpandable && !alwaysExpanded {
                    Button {
                        isExpanded.toggle()
                    } label: {
                        header(details, hasSubtitle: !lines.isEmpty)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("重置券")
                    .accessibilityValue(
                        isExpanded
                            ? String(localized: "\(summary.availableCount) 张，已展开")
                            : String(localized: "\(summary.availableCount) 张，已收起")
                    )
                    .accessibilityHint(isExpanded ? "收起到期明细" : "展开到期明细")
                    .accessibilityIdentifier("reset-credit-disclosure")
                } else {
                    header(details, hasSubtitle: !lines.isEmpty)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("重置券")
                        .accessibilityValue(String(localized: "\(summary.availableCount) 张"))
                }

                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    detailRow(line, columns: columns)
                        .padding(.leading, 34)
                        .privacySensitive()
                        .accessibilityIdentifier("reset-credit-detail-\(index)")
                }
            }
            .onChange(of: details.isExpandable) { _, expandable in
                if !expandable { isExpanded = alwaysExpanded }
            }
        }
        .onAppear { isExpanded = alwaysExpanded }
        .onDisappear { isExpanded = alwaysExpanded }
    }

    private var expiryBoundaries: [Date] {
        let now = Date()
        let dates = (summary.availableCreditExpiries ?? []).compactMap { $0 }
            + [summary.earliestExpiry].compactMap { $0 }
        return [now] + Set(dates.filter { $0 > now }).sorted()
    }

    private func header(_ details: ResetCreditDetails, hasSubtitle: Bool) -> some View {
        HStack(spacing: 12) {
            ResetCreditIcon()
            HStack(spacing: 6) {
                Text("重置券")
                if details.isExpandable && !alwaysExpanded {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 12)
            Text("\(summary.availableCount) 张")
                .monospacedDigit()
                .privacySensitive()
        }
        .font(.system(size: 15, weight: .regular))
        .foregroundStyle(.primary)
        .frame(height: hasSubtitle ? 36 : 54, alignment: hasSubtitle ? .bottom : .center)
        .contentShape(Rectangle())
    }

    private func formattedBatches(_ details: ResetCreditDetails, at now: Date) -> [ExpiryBatchText] {
        guard case .ready(let batches, _) = details else { return [] }
        let expiries = batches.map(\.expiresAt)
        return batches.map { batch in
            let parts = ResetCreditDateText.parts(
                batch.expiresAt, relativeTo: now, differentiatingFrom: expiries
            )
            let date = ResetCreditDateText.format(
                batch.expiresAt, relativeTo: now, differentiatingFrom: expiries
            )
            return ExpiryBatchText(
                cells: [String(localized: "\(batch.count) 张"), parts.date, parts.time, String(localized: "到期")],
                accessibilityText: String(localized: "\(batch.count) 张，\(date) 到期")
            )
        }
    }

    private func detailLines(_ details: ResetCreditDetails, batches: [ExpiryBatchText]) -> [DetailLine] {
        switch details {
        case .none:
            return []
        case .unknown:
            return [.message(String(localized: "到期时间未知"))]
        case .needsRefresh:
            return [.message(String(localized: "到期信息待刷新"))]
        case .ready(_, let unknownCount):
            if !isExpanded, unknownCount > 0 {
                return [.message(String(localized: "部分到期时间未知"))]
            }
            let visibleBatches = isExpanded ? batches : Array(batches.prefix(1))
            var lines = visibleBatches.map(DetailLine.batch)
            if isExpanded, unknownCount > 0 {
                lines.append(.message(String(localized: "另有 \(unknownCount) 张到期时间未知")))
            }
            return lines
        }
    }

    private func detailRow(_ line: DetailLine, columns: ExpiryColumns) -> some View {
        Group {
            switch line {
            case .batch(let batch):
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    ForEach(batch.cells.indices, id: \.self) { index in
                        Text(verbatim: batch.cells[index])
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(width: columns.widths[index], alignment: .leading)
                    }
                }
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: batch.accessibilityText))
            case .message(let text):
                Text(verbatim: text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: 13, weight: .regular))
        .foregroundStyle(.primary)
        .frame(width: 286, alignment: .leading)
        .frame(minHeight: 28, alignment: .leading)
    }
}

private enum DetailLine {
    case batch(ExpiryBatchText)
    case message(String)
}

private struct ExpiryBatchText {
    let cells: [String]
    let accessibilityText: String
}

private struct ExpiryColumns {
    let widths: [CGFloat]

    init(batches: [ExpiryBatchText]) {
        let minimums: [CGFloat] = [36, 60, 46, 26]
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        let ideal = minimums.indices.map { index in
            batches.reduce(minimums[index]) { width, batch in
                max(width, ceil((batch.cells[index] as NSString).size(withAttributes: [.font: font]).width))
            }
        }
        // All batches determine one layout, even while only the first is visible.
        // Distribute only the spare width; long cells then wrap without losing text.
        let extra = zip(ideal, minimums).map { $0 - $1 }
        let extraTotal = extra.reduce(0, +)
        let spare = 286 - 3 * 12 - minimums.reduce(0, +)
        let scale = extraTotal > 0 ? min(1, spare / extraTotal) : 1
        widths = zip(minimums, extra).map { $0 + $1 * scale }
    }
}
