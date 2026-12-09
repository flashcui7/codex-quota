import CodexQuotaCore
import SwiftUI

enum OverviewRoute: String, Codable, Hashable {
    case overview
}

struct CodexQuotaApp: App {
    @NSApplicationDelegateAdaptor(QuotaApplicationDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup(id: "quota-overview", for: OverviewRoute.self) { _ in
            OverviewView(model: model)
                .frame(minWidth: 420, minHeight: 480)
                .task { await model.run() }
        } defaultValue: {
            .overview
        }
        .defaultSize(width: 500, height: 560)
        .defaultLaunchBehavior(.suppressed)
        .handlesExternalEvents(matching: ["overview"])
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("刷新额度") {
                    Task { await model.refreshAll(intent: .manual) }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isAnyRefreshing)
            }
        }

        MenuBarExtra(
            isInserted: Binding(
                get: { model.showsPrimaryMenuBarSlot },
                set: { _ in }
            )
        ) {
            MenuPanelView(
                model: model,
                initialProvider: model.menuBarDisplayMode == .dualSlot ? .codex : nil
            )
            .task { await model.run() }
        } label: {
            MenuBarQuotaLabel(
                provider: model.menuBarDisplayMode == .dualSlot
                    ? .codex
                    : model.effectiveSingleSlotProvider,
                codexSnapshot: model.snapshot,
                codexPresentation: model.presentation,
                antigravitySnapshot: model.antigravitySnapshot,
                antigravityPresentation: model.antigravityPresentation
            )
            .task { await model.run() }
        }
        .menuBarExtraStyle(.window)

        MenuBarExtra(
            isInserted: Binding(
                get: { model.showsAntigravityMenuBarSlot },
                set: { _ in }
            )
        ) {
            MenuPanelView(model: model, initialProvider: .antigravity)
                .task { await model.run() }
        } label: {
            MenuBarQuotaLabel(
                provider: .antigravity,
                codexSnapshot: model.snapshot,
                codexPresentation: model.presentation,
                antigravitySnapshot: model.antigravitySnapshot,
                antigravityPresentation: model.antigravityPresentation
            )
            .task { await model.run() }
        }
        .menuBarExtraStyle(.window)
    }
}
