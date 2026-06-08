import AppKit

enum WinTabLogo {
    static func statusBarImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size)

        image.lockFocus()
        defer {
            image.unlockFocus()
            image.isTemplate = true
        }

        NSColor.clear.setFill()
        NSRect(origin: .zero, size: size).fill()

        drawSwitchMark(in: NSRect(x: 2.2, y: 2.2, width: 13.6, height: 13.6), foreground: .black, active: .black)

        return image
    }

    static func appIconImage(size: CGFloat = 128) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }

        let rect = NSRect(x: 0, y: 0, width: size, height: size)
        let background = NSBezierPath(roundedRect: rect.insetBy(dx: size * 0.07, dy: size * 0.07), xRadius: size * 0.22, yRadius: size * 0.22)
        NSGradient(colors: [
            NSColor(calibratedRed: 0.10, green: 0.45, blue: 1.00, alpha: 1.0),
            NSColor(calibratedRed: 0.22, green: 0.12, blue: 0.88, alpha: 1.0)
        ])?.draw(in: background, angle: -35)

        let markRect = rect.insetBy(dx: size * 0.23, dy: size * 0.20)
        drawSwitchMark(
            in: markRect,
            foreground: NSColor.white.withAlphaComponent(0.86),
            active: NSColor.white
        )

        return image
    }

    private static func drawSwitchMark(in rect: NSRect, foreground: NSColor, active: NSColor) {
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
            (index == 1 ? active : foreground).setFill()
            let path = NSBezierPath(roundedRect: bar, xRadius: barWidth * 0.5, yRadius: barWidth * 0.5)
            path.fill()
        }

        context.restoreGState()
    }
}
