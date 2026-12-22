import AppKit
import CoreGraphics
import SwiftUI

final class NativeLogoLoader {
    static let shared = NativeLogoLoader()

    private var cache: [String: NSImage] = [:]

    private init() {}

    func image(for provider: ProviderID, isDark: Bool) -> NSImage? {
        let key = "\(provider.rawValue)-\(isDark ? "dark" : "light")"
        if let cached = cache[key] {
            return cached
        }

        let loaded: NSImage?
        switch provider {
        case .antigravity:
            let raw = loadImage(fromPaths: [
                "/Applications/Antigravity.app/Contents/Resources/icon.icns"
            ]) ?? appIcon(at: "/Applications/Antigravity.app")
            loaded = raw.flatMap { Self.smoothDownsample($0, targetPixels: 128, trimNormalizedInset: 0.0) }

        case .codex:
            let preferred = isDark
                ? [
                    "/Applications/ChatGPT.app/Contents/Resources/icon-codex-dark-color.png",
                    "/Applications/ChatGPT.app/Contents/Resources/icon-codex-light.png",
                    "/Applications/ChatGPT.app/Contents/Resources/electron.icns"
                ]
                : [
                    "/Applications/ChatGPT.app/Contents/Resources/icon-codex-light.png",
                    "/Applications/ChatGPT.app/Contents/Resources/icon-codex-dark-color.png",
                    "/Applications/ChatGPT.app/Contents/Resources/electron.icns"
                ]
            if let path = preferred.first(where: { FileManager.default.fileExists(atPath: $0) }),
               let raw = NSImage(contentsOfFile: path) {
                // Codex 1024px icon PNGs have ~100px outer translucent drop-shadow margin (0.098 inset).
                // Trimming that outer shadow margin + multi-step high-quality downsampling removes all jagged halo pixels.
                let isCodexPNG = path.hasSuffix(".png")
                loaded = Self.smoothDownsample(
                    raw,
                    targetPixels: 128,
                    trimNormalizedInset: isCodexPNG ? 0.098 : 0.0
                )
            } else {
                let fallback = appIcon(at: "/Applications/Codex.app") ?? appIcon(at: "/Applications/ChatGPT.app")
                loaded = fallback.flatMap { Self.smoothDownsample($0, targetPixels: 128, trimNormalizedInset: 0.0) }
            }

        case .deepseek:
            let raw = loadBundledResource(named: "deepseek-whale", ext: "png")
                ?? loadImage(fromPaths: ["/Applications/DeepSeek.app/Contents/Resources/icon.icns"])
                ?? appIcon(at: "/Applications/DeepSeek.app")
            loaded = raw.flatMap { Self.smoothDownsample($0, targetPixels: 128, trimNormalizedInset: 0.0) }

        case .claude:
            let raw = loadImage(fromPaths: [
                "/Applications/Claude.app/Contents/Resources/electron.icns",
                "/Applications/Claude.app/Contents/Resources/icon.icns"
            ]) ?? appIcon(at: "/Applications/Claude.app")
                ?? loadBundledResource(named: "claude-color", ext: "png")
            loaded = raw.flatMap { Self.smoothDownsample($0, targetPixels: 128, trimNormalizedInset: 0.0) }

        case .workbuddy:
            let raw = loadImage(fromPaths: [
                "/Applications/WorkBuddy.app/Contents/Resources/icon.icns"
            ]) ?? appIcon(at: "/Applications/WorkBuddy.app")
            loaded = raw.flatMap { Self.smoothDownsample($0, targetPixels: 128, trimNormalizedInset: 0.0) }

        case .battery:
            loaded = nil
        }

        if let img = loaded {
            cache[key] = img
        }
        return loaded
    }

    private func loadBundledResource(named name: String, ext: String) -> NSImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: ext),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }

    private func loadImage(fromPaths paths: [String]) -> NSImage? {
        let fm = FileManager.default
        for path in paths where fm.fileExists(atPath: path) {
            if let img = NSImage(contentsOfFile: path) {
                return img
            }
        }
        return nil
    }

    private func appIcon(at appPath: String) -> NSImage? {
        guard FileManager.default.fileExists(atPath: appPath) else { return nil }
        return NSWorkspace.shared.icon(forFile: appPath)
    }

    /// Multi-step high-quality CoreGraphics downsampling (e.g. 1024 -> 384 -> 128) with optional shadow-margin crop
    /// so icons look razor-sharp and silky smooth at small sizes (20pt - 34pt) with zero jagged pixels.
    private static func smoothDownsample(_ image: NSImage, targetPixels: Int, trimNormalizedInset: CGFloat) -> NSImage? {
        var proposed = NSRect(origin: .zero, size: NSSize(width: 512, height: 512))
        guard var cg = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else {
            return image
        }

        if trimNormalizedInset > 0 && trimNormalizedInset < 0.4 {
            let w = CGFloat(cg.width)
            let h = CGFloat(cg.height)
            let dx = floor(w * trimNormalizedInset)
            let dy = floor(h * trimNormalizedInset)
            let cropRect = CGRect(x: dx, y: dy, width: max(1, w - dx * 2), height: max(1, h - dy * 2))
            if let cropped = cg.cropping(to: cropRect) {
                cg = cropped
            }
        }

        // Progressive halving avoids aliasing artifacts when shrinking 1024px icons down to 20pt
        var current = cg
        while current.width > targetPixels * 2 && current.height > targetPixels * 2 {
            let nextW = max(targetPixels, current.width / 2)
            let nextH = max(targetPixels, current.height / 2)
            guard let stepped = renderCGImage(current, width: nextW, height: nextH) else { break }
            current = stepped
        }

        guard let finalCG = renderCGImage(current, width: targetPixels, height: targetPixels) else {
            return image
        }
        return NSImage(cgImage: finalCG, size: NSSize(width: targetPixels / 2, height: targetPixels / 2))
    }

    private static func renderCGImage(_ cg: CGImage, width: Int, height: Int) -> CGImage? {
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.interpolationQuality = .high
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }
}
