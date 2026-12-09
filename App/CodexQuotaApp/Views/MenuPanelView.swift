import AppKit
import CodexQuotaCore
import SwiftUI

struct MenuPanelView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow

    private var minimum: QuotaItem? { model.snapshot?.menuMinimum }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summary

            if let snapshot = model.snapshot {
                if !snapshot.menuItems.isEmpty {
                    Divider().padding(.top, 16)
                    quotaList(snapshot.menuItems)
                }
                if model.presentation.showsResetCredits {
                    if snapshot.menuItems.isEmpty {
                        Divider().padding(.top, 16)
                    }
                    ResetCreditSection(summary: snapshot.resetCredits)
                }
            }

            Divider().padding(.top, 8)
            footer.padding(.top, 10)
        }
        .padding(20)
        .frame(width: 360)
        .background { MenuPanelSurface() }
        .alert("重置券到期提醒", isPresented: Binding(
            get: { model.reminderAlert != nil },
            set: { if !$0 { model.reminderAlert = nil } }
        )) {
            Button("好", role: .cancel) { model.reminderAlert = nil }
        } message: {
            Text(model.reminderAlert ?? "")
        }
    }

    @ViewBuilder
    private var summary: some View {
        switch model.presentation.availability {
        case .content:
            if let minimum {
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
                .accessibilityValue(summaryAccessibilityValue(minimum))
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
                Text(LocalizedStringKey(recoveryCopy))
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
    private func quotaList(_ items: [QuotaItem]) -> some View {
        let item = items.first
        MenuQuotaRow(item: item)
            .accessibilityHidden(item?.id == minimum?.id)
        Divider()
    }

    private var footer: some View {
        HStack(alignment: .center) {
            freshness
            Spacer()

            Button {
                Task { await model.refresh(intent: .manual) }
            } label: {
                if model.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 17, weight: .regular))
                }
            }
            .buttonStyle(.plain)
            .disabled(model.isRefreshing)
            .help("立即刷新")
            .accessibilityLabel("立即刷新额度")
            .accessibilityValue("正在刷新", isEnabled: model.isRefreshing)
            .frame(width: 28, height: 28)

            Menu {
                Button {
                    activateOverviewWindow()
                } label: {
                    Label("在窗口中打开", systemImage: "macwindow")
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
        switch model.presentation.freshness {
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

    private func summaryAccessibilityValue(_ item: QuotaItem) -> String {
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

    private func activateOverviewWindow() {
        model.prepareOverview(focusResetCredits: false)
        NSApp.activate(ignoringOtherApps: true)
        openWindow(id: "quota-overview", value: OverviewRoute.overview)
        Task { await model.overviewDidOpen() }
    }
}
