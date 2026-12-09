import AppKit
import SwiftUI

/// Observe actual window closure rather than view disappearance during SwiftUI updates.
struct OverviewWindowObserver: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> WindowAttachmentView {
        WindowAttachmentView(model: model)
    }

    func updateNSView(_ nsView: WindowAttachmentView, context: Context) {}

    final class WindowAttachmentView: NSView {
        private let model: AppModel
        private var closeObserver: NSObjectProtocol?

        init(model: AppModel) {
            self.model = model
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
            closeObserver = nil
            guard let window else { return }
            model.overviewWindow = window
            QuotaApplicationDelegate.current?.overviewWindowAttached()
            closeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { [weak model] _ in
                Task { @MainActor in model?.overviewDidClose() }
            }
        }

        isolated deinit {
            if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        }
    }
}
