import AppKit
import CodexQuotaCore
import SwiftUI

struct MenuPanelView: View {
    @Bindable var model: AppModel
    var initialProvider: QuotaProvider? = nil
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme

    private var activeProvider: QuotaProvider { model.selectedProvider }
    private var codexMinimum: QuotaItem? { model.snapshot?.menuMinimum }
    private var antigravityMinimum: AntigravityQuotaBucket? {
        model.antigravitySnapshot?.primaryMinimumBucket
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            providerSwitcher
                .padding(.bottom, 14)

            switch activeProvider {
            case .codex:
                codexContent
            case .antigravity:
                antigravityContent
            }

            Divider().padding(.top, 8)
            footer.padding(.top, 10)
        }
        .padding(20)
        .frame(width: 360)
        .background { MenuPanelSurface() }
        .onAppear {
            if let initialProvider {
                model.selectProvider(initialProvider)
            }
        }
        .alert("重置券到期提醒", isPresented: Binding(
            get: { model.reminderAlert != nil },
            set: { if !$0 { model.reminderAlert = nil } }
        )) {
            Button("好", role: .cancel) { model.reminderAlert = nil }
        } message: {
            Text(model.reminderAlert ?? "")
        }
    }

    private var providerSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(QuotaProvider.allCases) { provider in
                let selected = activeProvider == provider
                Button {
                    model.selectProvider(provider)
                } label: {
                    HStack(spacing: 6) {
                        switch provider {
                        case .codex:
                            CodexBrandIcon(size: 14)
                        case .antigravity:
                            AntigravityBrandIcon(size: 14)
                        }
                        Text(provider.displayName)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(selected ? .primary : .secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 24)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(
                                    colorScheme == .dark
                                        ? Color.white.opacity(0.20)
                                        : Color.white.opacity(0.92)
                                )
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换到 \(provider.displayName) 额度")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? Color.white.opacity(0.10)
                        : Color.black.opacity(0.06)
                )
        }
    }

    // MARK: - Codex View

    @ViewBuilder
    private var codexContent: some View {
        codexSummary

        if let snapshot = model.snapshot {
            if !snapshot.menuItems.isEmpty {
                Divider().padding(.top, 16)
                codexQuotaList(snapshot.menuItems)
            }
            if model.presentation.showsResetCredits {
                if snapshot.menuItems.isEmpty {
                    Divider().padding(.top, 16)
                }
                ResetCreditSection(summary: snapshot.resetCredits)
            }
        }
    }

    @ViewBuilder
    private var codexSummary: some View {
        switch model.presentation.availability {
        case .content:
            if let minimum = codexMinimum {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Codex 额度")
                        .font(.system(size: 15, weight: .medium))
                    Text(
                        Double(minimum.remainingPercent) / 100,
                        format: .percent.precision(.fractionLength(0))
                    )
                        .font(.system(size: 42, weight: .semibold))
                        .monospacedDigit()
                        .privacySensitive()
                        .accessibilityHidden(true)
                    HStack {
                        Text("\(minimum.shortName) · \(String(localized: QuotaWindowLabel.remaining(durationMinutes: minimum.windowDurationMinutes)))")
                        Spacer()
                        if let reset = minimum.upcomingReset(at: Date()) {
                            Text(
                                "下次重置 \(reset, format: .dateTime.month().day().hour().minute())"
                            )
                                .privacySensitive()
                        }
                    }
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    String(localized: "当前最低额度，\(minimum.shortName)")
                )
                .accessibilityValue(codexSummaryAccessibilityValue(minimum))
            }
        case .empty:
            ContentUnavailableView(
                "暂无 Codex 额度信息",
                systemImage: "gauge.with.dots.needle.0percent"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        case .loading:
            ProgressView("正在读取额度…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
        case .unavailable:
            ContentUnavailableView {
                Label("暂时无法读取额度", systemImage: "gauge.with.dots.needle.0percent")
            } description: {
                Text(LocalizedStringKey(codexRecoveryCopy))
            } actions: {
                Button("在窗口中打开…") {
                    activateOverviewWindow()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    @ViewBuilder
    private func codexQuotaList(_ items: [QuotaItem]) -> some View {
        let item = items.first
        MenuQuotaRow(item: item)
            .accessibilityHidden(item?.id == codexMinimum?.id)
        Divider()
    }

    // MARK: - Antigravity View

    @ViewBuilder
    private var antigravityContent: some View {
        antigravitySummary

        if let snapshot = model.antigravitySnapshot, !snapshot.groups.isEmpty {
            Divider().padding(.top, 16)
            ForEach(Array(snapshot.groups.enumerated()), id: \.element.id) { index, group in
                if index > 0 {
                    Divider()
                }
                AntigravityPoolSection(group: group)
            }
        }
    }

    @ViewBuilder
    private var antigravitySummary: some View {
        switch model.antigravityPresentation.availability {
        case .content:
            if let primaryGroup = model.antigravitySnapshot?.primaryGroup,
               let minimum = antigravityMinimum
            {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Antigravity 额度")
                        .font(.system(size: 15, weight: .medium))
                    Text(
                        Double(minimum.remainingPercent) / 100,
                        format: .percent.precision(.fractionLength(0))
                    )
                        .font(.system(size: 42, weight: .semibold))
                        .monospacedDigit()
                        .privacySensitive()
                        .accessibilityHidden(true)
                    HStack {
                        Text("\(primaryGroup.displayName) · \(minimum.remainingWindowLabel)")
                        Spacer()
                        if let reset = minimum.upcomingReset(at: Date()) {
                            Text(
                                "下次重置 \(reset, format: .dateTime.month().day().hour().minute())"
                            )
                                .privacySensitive()
                        }
                    }
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("当前主力池最低额度，\(primaryGroup.displayName)")
                .accessibilityValue(antigravitySummaryAccessibilityValue(minimum))
            }
        case .empty:
            ContentUnavailableView(
                "暂无 Antigravity 额度信息",
                systemImage: "gauge.with.dots.needle.0percent"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        case .loading:
            ProgressView("正在读取 Antigravity 额度…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
        case .unavailable:
            ContentUnavailableView {
                Label("暂时无法读取额度", systemImage: "gauge.with.dots.needle.0percent")
            } description: {
                Text(antigravityRecoveryCopy)
            } actions: {
                Button("在窗口中打开…") {
                    activateOverviewWindow()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        let refreshingActive = model.isRefreshingProvider(activeProvider)
        return HStack(alignment: .center) {
            freshness
            Spacer()

            Button {
                Task { await model.refreshAll(intent: .manual) }
            } label: {
                if refreshingActive {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 17, weight: .regular))
                }
            }
            .buttonStyle(.plain)
            .disabled(refreshingActive)
            .help("立即刷新")
            .accessibilityLabel("立即刷新额度")
            .accessibilityValue("正在刷新", isEnabled: refreshingActive)
            .frame(width: 28, height: 28)

            Menu {
                Button {
                    activateOverviewWindow()
                } label: {
                    Label("在窗口中打开", systemImage: "macwindow")
                }

                Divider()

                Picker(
                    "菜单栏显示方式",
                    selection: Binding(
                        get: { model.menuBarDisplayMode },
                        set: { model.setMenuBarDisplayMode($0) }
                    )
                ) {
                    Text("单栏位（随面板切换）").tag(MenuBarDisplayMode.singleSlot)
                    Text("双栏位（运行中并排显示）").tag(MenuBarDisplayMode.dualSlot)
                }

                Divider()

                Toggle("重置券到期提醒", isOn: Binding(
                    get: { model.remindersEnabled },
                    set: { enabled in Task { await model.setRemindersEnabled(enabled) } }
                ))
                .disabled(model.isChangingReminders)
                if let message = model.reminderStatusMessage {
                    Text(message).font(.caption)
                }

                Divider()

                Button("关于 Codex 额度") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
                Button("退出 Codex 额度") {
                    model.suppressUntilNextCodexLaunchAndTerminate()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .regular))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("更多")
            .accessibilityLabel("更多操作")
            .frame(width: 28, height: 28)
        }
    }

    @ViewBuilder
    private var freshness: some View {
        let activeFreshness: PresentationFreshness = switch activeProvider {
        case .codex: model.presentation.freshness
        case .antigravity: model.antigravityPresentation.freshness
        }

        switch activeFreshness {
        case .neverUpdated:
            Text("尚未更新")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
        case .current(let lastUpdate):
            Text("上次更新 \(lastUpdate, format: .relative(presentation: .named))")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .privacySensitive()
        case .cachedFailure(let lastSuccess):
            Text("无法更新 · 上次成功 \(lastSuccess, format: .relative(presentation: .named))")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .privacySensitive()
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

    private func codexSummaryAccessibilityValue(_ item: QuotaItem) -> String {
        let window = String(
            localized: QuotaWindowLabel.short(
                durationMinutes: item.windowDurationMinutes
            )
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

    private func antigravitySummaryAccessibilityValue(_ bucket: AntigravityQuotaBucket) -> String {
        let percentage = (Double(bucket.remainingPercent) / 100).formatted(
            .percent.precision(.fractionLength(0))
        )
        guard let reset = bucket.upcomingReset(at: Date()) else {
            return "\(bucket.shortWindowLabel)，剩余 \(percentage)"
        }
        let resetText = reset.formatted(.dateTime.month().day().hour().minute())
        return "\(bucket.shortWindowLabel)，剩余 \(percentage)，下次重置 \(resetText)"
    }

    private func activateOverviewWindow() {
        model.prepareOverview(focusResetCredits: false)
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "quota-overview", value: OverviewRoute.overview)
        Task { await model.overviewDidOpen() }
    }
}
