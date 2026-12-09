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
        .defaultSize(width: 500, height: 540)
        .defaultLaunchBehavior(.suppressed)
        .handlesExternalEvents(matching: ["overview"])
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .toolbar) {
                Button("刷新额度") {
                    Task { await model.refresh(intent: .manual) }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isRefreshing)
            }
        }

        MenuBarExtra(isInserted: Binding(get: { model.showsMenuBar }, set: { _ in })) {
            MenuPanelView(model: model)
                .task { await model.run() }
        } label: {
            MenuBarQuotaLabel(
                snapshot: model.snapshot,
                presentation: model.presentation
            )
            .task { await model.run() }
        }
        .menuBarExtraStyle(.window)
    }
}
