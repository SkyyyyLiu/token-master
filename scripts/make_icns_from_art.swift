#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Masks a full-bleed 1:1 square artwork cleanly into a macOS standard Big Sur / Sequoia squircle icon
// (1024x1024 transparent canvas with standard 100px margin and natural soft drop shadow, NO thick inner border).

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("Usage: make_icns_from_art.swift <input_image> <output_1024_png>\n", stderr)
    exit(1)
}

let inPath = args[1]
let outPath = args[2]
let zoomFactor: CGFloat = args.count >= 4 ? max(1.0, CGFloat(Double(args[3]) ?? 1.0)) : 1.0

guard let nsImg = NSImage(contentsOfFile: inPath),
      let srcCG = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Failed to load input image: \(inPath)\n", stderr)
    exit(1)
}

// Center-crop to 1:1 square with optional proportional zoom-in
let sw = CGFloat(srcCG.width)
let sh = CGFloat(srcCG.height)
let baseSide = min(sw, sh)
let zoomedSide = baseSide / zoomFactor
let cropRect = CGRect(
    x: (sw - zoomedSide) / 2.0,
    y: (sh - zoomedSide) / 2.0,
    width: zoomedSide,
    height: zoomedSide
)
guard let squareCG = srcCG.cropping(to: cropRect) else {
    fputs("Failed to crop square\n", stderr)
    exit(1)
}

let size: CGFloat = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()

guard let ctx = CGContext(
    data: nil,
    width: Int(size),
    height: Int(size),
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

// Standard macOS icon squircle bounds (~100px transparent outer margin on 1024px canvas)
let inset: CGFloat = 100
let iconRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let radius: CGFloat = iconRect.width * 0.225
let squircle = NSBezierPath(roundedRect: iconRect, xRadius: radius, yRadius: radius).cgPath

// 1. Subtle natural macOS Dock shadow
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: NSColor.black.withAlphaComponent(0.38).cgColor)
ctx.addPath(squircle)
ctx.setFillColor(NSColor(red: 0.08, green: 0.09, blue: 0.16, alpha: 1.0).cgColor)
ctx.fillPath()
ctx.restoreGState()

// 2. Draw full-bleed artwork clipped cleanly to the borderless squircle
ctx.saveGState()
ctx.addPath(squircle)
ctx.clip()
ctx.draw(squareCG, in: iconRect)
ctx.restoreGState()

// 3. Whisper-thin 1.5px glass edge sheen (no visible frame, just crisp macOS edge anti-aliasing)
ctx.saveGState()
let sheenPath = NSBezierPath(roundedRect: iconRect.insetBy(dx: 0.8, dy: 0.8), xRadius: radius - 0.8, yRadius: radius - 0.8).cgPath
ctx.addPath(sheenPath)
ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.16).cgColor)
ctx.setLineWidth(1.5)
ctx.strokePath()
ctx.restoreGState()

guard let finalCG = ctx.makeImage() else {
    fputs("Failed to render final icon\n", stderr)
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: finalCG)
guard let data = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
try data.write(to: URL(fileURLWithPath: outPath))
print("Created borderless macOS squircle icon: \(outPath)")
