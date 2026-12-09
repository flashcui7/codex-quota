import AppKit
import SwiftUI

struct GPTBrandIcon: View {
    var body: some View {
        Group {
            if let image = Self.officialTemplate {
                Image(nsImage: image)
                    .resizable()
                    .renderingMode(.template)
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 18, height: 18)
            }
        }
        .foregroundStyle(.primary)
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }

    private static let officialTemplate: NSImage? = {
        let candidates = [
            Bundle.main.url(forResource: "GPTTemplate", withExtension: "png"),
            URL(fileURLWithPath: "/Applications/ChatGPT.app/Contents/Resources/chatgptTemplate@2x.png"),
            URL(fileURLWithPath: "/Applications/Codex.app/Contents/Resources/chatgptTemplate@2x.png"),
        ]
        return candidates.compactMap { $0 }.lazy.compactMap(NSImage.init(contentsOf:)).first
    }()
}
