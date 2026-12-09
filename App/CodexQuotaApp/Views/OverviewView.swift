import CodexQuotaCore
import SwiftUI

struct OverviewView: View {
    @Bindable var model: AppModel
    @AccessibilityFocusState private var creditsFocused: Bool

    private var codexAvailability: PresentationAvailability {
        guard let snapshot = model.snapshot else { return model.presentation.availability }
        return snapshot.items.isEmpty ? .empty : .content
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    codexContent
                    antigravityContent
                    status
                }
                .formStyle(.grouped)
                .onChange(of: model.creditFocusRequest, initial: true) { _, _ in
                    focusCredits(using: proxy)
                }
                .onChange(of: model.snapshot) { _, _ in
                    focusCredits(using: proxy)
                }
            }
            .navigationTitle("额度总览")
            .toolbar {
                ToolbarItem {
                    Button {
                        Task { await model.refreshAll(intent: .manual) }
                    } label: {
                        if model.isAnyRefreshing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("刷新额度", systemImage: "arrow.clockwise")
                        }
                    }
                    .disabled(model.isAnyRefreshing)
                    .help("立即刷新全部额度")
                    .accessibilityLabel("刷新额度")
                    .accessibilityValue("正在刷新", isEnabled: model.isAnyRefreshing)
                }
            }
        }
        .background { OverviewWindowObserver(model: model).frame(width: 0, height: 0) }
        .handlesExternalEvents(preferring: ["overview"], allowing: ["overview"])
        .onOpenURL { url in
            guard SharedQuotaConfiguration.isOverviewURL(url) else { return }
            Task { await model.overviewDidOpen() }
        }
    }

    private func focusCredits(using proxy: ScrollViewProxy) {
        guard let request = model.creditFocusRequest, model.snapshot != nil else { return }
        proxy.scrollTo("overview-reset-credit-section", anchor: .top)
        creditsFocused = true
        model.consumeCreditFocus(request)
    }

    @ViewBuilder
    private var codexContent: some View {
        switch codexAvailability {
        case .content:
            if let snapshot = model.snapshot {
                Section("Codex 额度") {
                    ForEach(snapshot.items) { item in
                        QuotaRow(item: item)
                    }
                }
                resetCredits(snapshot.resetCredits)
            }
        case .empty:
            Section("Codex 额度") {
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
            Section("Codex 额度") {
                ProgressView("正在读取 Codex 额度…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            }
        case .unavailable:
            Section("Codex 额度") {
                ContentUnavailableView {
                    Label("暂时无法读取 Codex 额度", systemImage: "gauge.with.dots.needle.0percent")
                } description: {
                    Text(LocalizedStringKey(codexRecoveryCopy))
                } actions: {
                    Button("重试") {
                        Task { await model.refresh(intent: .manual) }
                    }
                    .disabled(model.isRefreshing)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
        }
    }

    @ViewBuilder
    private var antigravityContent: some View {
        switch model.antigravityPresentation.availability {
        case .content:
            if let snapshot = model.antigravitySnapshot {
                Section("Antigravity 额度") {
                    ForEach(snapshot.groups) { group in
                        AntigravityPoolSection(group: group, alwaysExpanded: true)
                    }
                }
            }
        case .empty:
            Section("Antigravity 额度") {
                ContentUnavailableView(
                    "暂无 Antigravity 额度信息",
                    systemImage: "gauge.with.dots.needle.0percent"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
        case .loading:
            Section("Antigravity 额度") {
                ProgressView("正在读取 Antigravity 额度…")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            }
        case .unavailable:
            Section("Antigravity 额度") {
                ContentUnavailableView {
                    Label("暂时无法读取 Antigravity 额度", systemImage: "gauge.with.dots.needle.0percent")
                } description: {
                    Text(antigravityRecoveryCopy)
                } actions: {
                    Button("重试") {
                        Task { await model.refreshAntigravity(intent: .manual) }
                    }
                    .disabled(model.isRefreshingAntigravity)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
        }
    }

    @ViewBuilder
    private func resetCredits(_ summary: ResetCreditSummary) -> some View {
        Section {
            ResetCreditSection(summary: summary, alwaysExpanded: true)
                .accessibilityFocused($creditsFocused)
        }
        .id("overview-reset-credit-section")
        .accessibilityIdentifier("overview-reset-credit-section")
    }

    @ViewBuilder
    private var status: some View {
        Section("数据状态") {
            freshnessRow(title: "Codex", freshness: model.presentation.freshness)
            freshnessRow(title: "Antigravity", freshness: model.antigravityPresentation.freshness)
        }
    }

    @ViewBuilder
    private func freshnessRow(title: String, freshness: PresentationFreshness) -> some View {
        switch freshness {
        case .neverUpdated:
            LabeledContent(title, value: "尚未更新")
        case .current(let lastUpdate):
            LabeledContent(title) {
                Text("上次更新 \(lastUpdate, format: .relative(presentation: .named))")
                    .privacySensitive()
            }
        case .cachedFailure(let lastSuccess):
            LabeledContent(title) {
                Text("无法更新 · 上次成功 \(lastSuccess, format: .relative(presentation: .named))")
                    .privacySensitive()
            }
        }
    }

    private var codexRecoveryCopy: String {
        switch model.presentation.recoveryCategory {
        case .codexNotInstalled:
            "请先安装 Codex。"
        case .timedOut:
            "Codex 响应较慢，请稍后重试。"
        case .unavailable, nil:
            "暂时无法读取额度，请稍后重试。"
        }
    }

    private var antigravityRecoveryCopy: String {
        switch model.antigravityPresentation.recoveryCategory {
        case .cliNotInstalled:
            "请先安装官方 Antigravity CLI（agy）。"
        case .authenticationRequired:
            "请先在终端运行 agy 完成账号登录。"
        case .timedOut:
            "Antigravity 响应较慢，请稍后重试。"
        case .unavailable, nil:
            "暂时无法读取 Antigravity 额度，请稍后重试。"
        }
    }
}
