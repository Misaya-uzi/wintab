#!/usr/bin/env swift
import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: generate_app_icon.swift <output.icns>\n".utf8))
    exit(2)
}

let outputURL = URL(fileURLWithPath: arguments[1])
let fileManager = FileManager.default
let rootURL = outputURL.deletingLastPathComponent()
let iconsetURL = rootURL.appendingPathComponent("WinTab.iconset", isDirectory: true)

try? fileManager.removeItem(at: iconsetURL)
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    defer { image.unlockFocus() }

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let bg = NSBezierPath(
        roundedRect: rect.insetBy(dx: size * 0.075, dy: size * 0.075),
        xRadius: size * 0.22,
        yRadius: size * 0.22
    )
    NSGradient(colors: [
        NSColor(calibratedRed: 0.09, green: 0.48, blue: 1.0, alpha: 1.0),
        NSColor(calibratedRed: 0.29, green: 0.18, blue: 0.95, alpha: 1.0)
    ])?.draw(in: bg, angle: -35)

    let markRect = rect.insetBy(dx: size * 0.24, dy: size * 0.20)
    drawSwitchMark(in: markRect)
    return image
}

func drawSwitchMark(in rect: NSRect) {
    guard let context = NSGraphicsContext.current?.cgContext else { return }
    context.saveGState()
    context.translateBy(x: rect.midX, y: rect.midY)
    context.rotate(by: -0.18)
    context.translateBy(x: -rect.midX, y: -rect.midY)

    let barWidth = rect.width * 0.22
    let gap = rect.width * 0.10
    let shortHeight = rect.height * 0.70
    let tallHeight = rect.height * 0.92
    let startX = rect.midX - barWidth * 1.5 - gap

    let bars = [
        NSRect(x: startX, y: rect.midY - shortHeight / 2, width: barWidth, height: shortHeight),
        NSRect(x: startX + barWidth + gap, y: rect.midY - tallHeight / 2, width: barWidth, height: tallHeight),
        NSRect(x: startX + (barWidth + gap) * 2, y: rect.midY - shortHeight / 2, width: barWidth, height: shortHeight)
    ]

    for (index, bar) in bars.enumerated() {
        (index == 1 ? NSColor.white : NSColor.white.withAlphaComponent(0.82)).setFill()
        NSBezierPath(roundedRect: bar, xRadius: barWidth / 2, yRadius: barWidth / 2).fill()
    }

    context.restoreGState()
}

func writePNG(_ image: NSImage, pixels: Int, name: String) throws {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    bitmap.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "WinTabIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "PNG conversion failed"])
    }
    try data.write(to: iconsetURL.appendingPathComponent(name))
}

let icon = drawIcon(size: 1024)
try writePNG(icon, pixels: 16, name: "icon_16x16.png")
try writePNG(icon, pixels: 32, name: "icon_16x16@2x.png")
try writePNG(icon, pixels: 32, name: "icon_32x32.png")
try writePNG(icon, pixels: 64, name: "icon_32x32@2x.png")
try writePNG(icon, pixels: 128, name: "icon_128x128.png")
try writePNG(icon, pixels: 256, name: "icon_128x128@2x.png")
try writePNG(icon, pixels: 256, name: "icon_256x256.png")
try writePNG(icon, pixels: 512, name: "icon_256x256@2x.png")
try writePNG(icon, pixels: 512, name: "icon_512x512.png")
try writePNG(icon, pixels: 1024, name: "icon_512x512@2x.png")

try? fileManager.removeItem(at: outputURL)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetURL.path, "-o", outputURL.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else {
    throw NSError(domain: "WinTabIcon", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
}
