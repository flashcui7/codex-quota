import AppKit
import SwiftUI

struct MenuPanelSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Color(nsColor: .windowBackgroundColor)
            .opacity(reduceTransparency ? 1 : 0.84)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
