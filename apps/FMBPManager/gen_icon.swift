import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: gen_icon.swift <output_png_path>\n", stderr)
    exit(1)
}
let outPath = CommandLine.arguments[1]
let size = 1024

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let rect = NSRect(x: 84, y: 84, width: 856, height: 856)
let radius: CGFloat = 196
let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

// Deep Apple blue-indigo-purple gradient
let grad = NSGradient(colors: [
    NSColor(calibratedRed: 0.14, green: 0.46, blue: 0.98, alpha: 1.0),
    NSColor(calibratedRed: 0.35, green: 0.28, blue: 0.92, alpha: 1.0),
    NSColor(calibratedRed: 0.47, green: 0.19, blue: 0.85, alpha: 1.0)
])!
grad.draw(in: path, angle: -52)

// Subtle top highlight glass rim
NSColor.white.withAlphaComponent(0.24).setStroke()
let rim = NSBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), xRadius: radius - 4, yRadius: radius - 4)
rim.lineWidth = 6
rim.stroke()

// Soft translucent center disc
let discRect = NSRect(x: 242, y: 242, width: 540, height: 540)
let disc = NSBezierPath(ovalIn: discRect)
NSColor.white.withAlphaComponent(0.12).setFill()
disc.fill()

// SF Symbol cpu.fill rendered crisply in white
let cfg = NSImage.SymbolConfiguration(pointSize: 340, weight: .medium)
if let sym = NSImage(systemSymbolName: "cpu.fill", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
    let tinted = NSImage(size: sym.size)
    tinted.lockFocus()
    NSColor.white.set()
    let symBounds = NSRect(origin: .zero, size: sym.size)
    sym.draw(in: symBounds, from: .zero, operation: .sourceOver, fraction: 1.0)
    symBounds.fill(using: .sourceAtop)
    tinted.unlockFocus()

    let drawW = sym.size.width
    let drawH = sym.size.height
    let drawRect = NSRect(
        x: (CGFloat(size) - drawW) / 2.0,
        y: (CGFloat(size) - drawH) / 2.0,
        width: drawW,
        height: drawH
    )
    tinted.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 0.96)
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outPath))
