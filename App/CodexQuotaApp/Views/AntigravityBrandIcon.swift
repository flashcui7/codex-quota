import AppKit
import CodexQuotaCore
import SwiftUI

struct AntigravityBrandIcon: View {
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
            Bundle.main.url(forResource: "AntigravityIcon", withExtension: "icns"),
            URL(fileURLWithPath: "/Applications/Antigravity.app/Contents/Resources/icon.icns"),
        ]
        for url in candidates.compactMap({ $0 }) {
            if let raw = NSImage(contentsOf: url),
               let normalized = ClientIconNormalizer.normalize(raw)
            {
                return normalized
            }
        }
        if let appURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: WatchedAppBundleIdentifiers.antigravity
        ) {
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            return ClientIconNormalizer.normalize(icon)
        }
        return nil
    }()
}

enum ClientIconNormalizer {
    /// Trims inconsistent transparent/drop-shadow outer margins across `.png` and `.icns`
    /// client app icons so every tool's logo renders at the exact same visual size.
    static func normalize(_ image: NSImage) -> NSImage? {
        guard let cgImage = highestResolutionCGImage(from: image) else {
            image.isTemplate = false
            return image
        }

        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return image }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var minX = width
        var minY = height
        var maxX = 0
        var maxY = 0
        for y in 0..<height {
            let rowOffset = y * width * 4
            for x in 0..<width {
                let alpha = pixels[rowOffset + x * 4 + 3]
                if alpha > 160 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }

        guard minX <= maxX, minY <= maxY else {
            image.isTemplate = false
            return image
        }

        // Keep a tiny 1% anti-aliasing margin so rounded corners stay crisp.
        let boxWidth = maxX - minX + 1
        let boxHeight = maxY - minY + 1
        let side = max(boxWidth, boxHeight)
        let pad = max(1, Int((Double(side) * 0.015).rounded()))
        let centerX = Double(minX + maxX) / 2.0
        let centerY = Double(minY + maxY) / 2.0
        let cropSide = min(max(width, height), side + pad * 2)
        let originX = max(0, min(width - cropSide, Int((centerX - Double(cropSide) / 2.0).rounded())))
        let originY = max(0, min(height - cropSide, Int((centerY - Double(cropSide) / 2.0).rounded())))
        let cropRect = CGRect(x: originX, y: originY, width: cropSide, height: cropSide)

        guard let cropped = cgImage.cropping(to: cropRect) else {
            image.isTemplate = false
            return image
        }
        let result = NSImage(cgImage: cropped, size: NSSize(width: 64, height: 64))
        result.isTemplate = false
        return result
    }

    private static func highestResolutionCGImage(from image: NSImage) -> CGImage? {
        let bestRep = image.representations.max { lhs, rhs in
            (lhs.pixelsWide * lhs.pixelsHigh) < (rhs.pixelsWide * rhs.pixelsHigh)
        }
        if let bestRep,
           let cg = bestRep.cgImage(forProposedRect: nil, context: nil, hints: nil)
        {
            return cg
        }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}

@MainActor
enum ClientMenuBarLogoImage {
    static func sourceImage(for provider: QuotaProvider) -> NSImage? {
        switch provider {
        case .codex: CodexBrandIcon.officialImage
        case .antigravity: AntigravityBrandIcon.officialImage
        }
    }
}
