import CodexQuotaCore
import SwiftUI

struct OverviewView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            Form {
                content
                status
            }
            .formStyle(.grouped)
            .navigationTitle("Codex 额度")
            .toolbar {
                ToolbarItem {
                    Button {
                        Task { await model.refresh(intent: .manual) }
                    } label: {
                        if model.isRefreshing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("刷新额度", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(model.isRefreshing)
                    .help("立即刷新额度")
                    .accessibilityLabel("刷新额度")
                    .accessibilityValue("正在刷新", isEnabled: model.isRefreshing)
                }
            }
        }
        .handlesExternalEvents(preferring: ["overview"], allowing: ["overview"])
        .onOpenURL { url in
            guard SharedQuotaConfiguration.isOverviewURL(url) else { return }
            Task { await model.refresh(intent: .manual) }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.presentation.availability {
        case .content:
            if let snapshot = model.snapshot {
                Section("额度") {
                    ForEach(snapshot.items) { item in
                        QuotaRow(item: item)
                    }
                }
                resetCredits(snapshot.resetCredits)
            }
        case .empty:
            Section {
                ContentUnavailableView(
                    "当前账户没有使用限额",
                    systemImage: "gauge.with.dots.needle.0percent"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
            if let snapshot = model.snapshot {
                resetCredits(snapshot.resetCredits)
            }
        case .loading:
            Section {
                ProgressView("正在读取额度…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            }
        case .unavailable:
            Section {
                ContentUnavailableView {
                    Label("暂时无法读取额度", systemImage: "gauge.with.dots.needle.0percent")
                } description: {
                    Text(LocalizedStringKey(recoveryCopy))
                } actions: {
                    Button("重试") {
                        Task { await model.refresh(intent: .manual) }
                    }
                    .disabled(model.isRefreshing)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
    }

    @ViewBuilder
    private func resetCredits(_ summary: ResetCreditSummary) -> some View {
        Section("重置券") {
            LabeledContent("可用数量") {
                Text("\(summary.availableCount) 张")
                    .monospacedDigit()
                    .privacySensitive()
            }
            if let expiry = summary.earliestExpiry, summary.availableCount > 0 {
                LabeledContent("最近到期") {
                    Text(expiry, format: .dateTime.month().day().hour().minute())
                        .privacySensitive()
                }
            } else if summary.availableCount == 0 {
                LabeledContent("状态", value: "暂无可用券")
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        Section("数据状态") {
            switch model.presentation.freshness {
            case .neverUpdated:
                LabeledContent("上次更新", value: "尚未更新")
            case .current(let lastUpdate):
                LabeledContent("上次更新") {
                    Text(lastUpdate, format: .relative(presentation: .named))
                        .privacySensitive()
                }
            case .cachedFailure(let lastSuccess):
                LabeledContent("状态", value: "无法更新")
                LabeledContent("上次成功") {
                    Text(lastSuccess, format: .relative(presentation: .named))
                        .privacySensitive()
                }
            }
        }
    }

    private var recoveryCopy: String {
        switch model.presentation.recoveryCategory {
        case .codexNotInstalled:
            "请先安装 Codex。"
        case .timedOut:
            "Codex 响应较慢，请稍后重试。"
        case .unavailable, nil:
            "暂时无法读取额度，请稍后重试。"
        }
    }
}
