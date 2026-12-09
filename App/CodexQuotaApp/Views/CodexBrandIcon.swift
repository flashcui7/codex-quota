import AppKit
import SwiftUI

struct CodexBrandIcon: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let image = Self.officialImage {
                Image(nsImage: image)
                    .resizable()
                    .renderingMode(.original)
                    .interpolation(.high)
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    static let officialImage: NSImage? = {
        let candidates: [URL?] = [
            Bundle.main.url(forResource: "CodexIcon", withExtension: "png"),
            URL(fileURLWithPath: "/Applications/ChatGPT.app/Contents/Resources/icon-codex-light.png"),
            URL(fileURLWithPath: "/Applications/Codex.app/Contents/Resources/icon-codex-light.png"),
        ]
        for url in candidates.compactMap({ $0 }) {
            if let raw = NSImage(contentsOf: url),
               let normalized = ClientIconNormalizer.normalize(raw)
            {
                return normalized
            }
        }
        return nil
    }()
}
