import AppKit
import SwiftUI

struct CodexBrandIcon: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let image = Self.officialImage {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static let officialImage: NSImage? = {
        let bundled = Bundle.main.url(forResource: "CodexIcon", withExtension: "png")
        let installed = URL(
            fileURLWithPath: "/Applications/ChatGPT.app/Contents/Resources/icon-codex-light.png"
        )
        return NSImage(contentsOf: bundled ?? installed)
    }()
}
