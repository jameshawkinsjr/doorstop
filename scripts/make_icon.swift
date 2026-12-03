// Renders Resources/AppIcon.icns from the hand-drawn door in drawIcon().
// Run via scripts/make_icon.sh.
import AppKit

@main
enum MakeIcon {
    static func main() throws {
        let output = CommandLine.arguments[1]
        let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
        try? FileManager.default.removeItem(at: iconset)
        try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let suffix = scale == 1 ? "" : "@2x"
                let png = try render(pixels: points * scale)
                try png.write(to: iconset.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
            }
        }

        let iconutil = Process()
        iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        iconutil.arguments = ["-c", "icns", iconset.path, "-o", output]
        try iconutil.run()
        iconutil.waitUntilExit()
        guard iconutil.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
    }

    static func render(pixels: Int) throws -> Data {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { throw CocoaError(.coderInvalidValue) }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        // Draw in a 1024-unit space regardless of output size.
        let scale = CGFloat(pixels) / 1024
        NSAffineTransform(transform: { let t = NSAffineTransform(); t.scale(by: scale); return t }() as AffineTransform).concat()
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.coderInvalidValue) }
        return data
    }

    static func color(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    /// A closed door in its frame, drawn flat to the Devonshire Labs icon style
    /// (devonshire-labs/docs/app-icon-style.md). Drawn by hand: SF Symbols may not be used in app icons.
    static func drawIcon() {
        // Background tile on Apple's standard 824pt grid, one flat colour, with a soft drop shadow.
        let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
        shadow.shadowOffset = NSSize(width: 0, height: -12)
        shadow.shadowBlurRadius = 24
        shadow.set()
        color(0xF59E0B).setFill()
        tile.fill()
        NSGraphicsContext.restoreGraphicsState()

        let door = NSRect(x: 367, y: 225, width: 290, height: 540)
        // The frame: round at the top, standing on the same floor as the door.
        color(0x7C2D12).setFill()
        NSBezierPath(roundedRect: NSRect(x: door.minX - 34, y: door.minY, width: door.width + 68, height: door.height + 34), xRadius: 48, yRadius: 48).fill()
        NSRect(x: door.minX - 34, y: door.minY, width: door.width + 68, height: 48).fill()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: door, xRadius: 26, yRadius: 26).fill()
        color(0x7C2D12).setFill()
        NSBezierPath(ovalIn: NSRect(x: 590, y: 471, width: 48, height: 48)).fill()  // knob
    }
}
