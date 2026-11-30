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

    static func drawIcon() {
        // Background tile on Apple's standard 824pt grid, with a soft drop shadow.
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
        NSGradient(starting: color(0xFBBF24), ending: color(0xD97706))?.draw(in: tile, angle: -90)

        // A door swung open towards us and held by a wedge, drawn by hand: SF Symbols may not be used in app icons.
        func polygon(_ points: [(CGFloat, CGFloat)]) -> NSBezierPath {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: points[0].0, y: points[0].1))
            for p in points.dropFirst() { path.line(to: NSPoint(x: p.0, y: p.1)) }
            path.close()
            return path
        }
        let doorway = NSBezierPath(roundedRect: NSRect(x: 470, y: 250, width: 300, height: 520), xRadius: 24, yRadius: 24)
        let door = polygon([(470, 250), (470, 770), (320, 830), (320, 190)])
        let wedge = polygon([(250, 150), (380, 150), (250, 210)])

        NSGraphicsContext.saveGraphicsState()
        let doorShadow = NSShadow()
        doorShadow.shadowColor = NSColor(srgbRed: 0.45, green: 0.2, blue: 0, alpha: 0.35)
        doorShadow.shadowOffset = NSSize(width: 0, height: -14)
        doorShadow.shadowBlurRadius = 22
        doorShadow.set()
        color(0x7C2D12).setFill()
        doorway.fill()
        wedge.fill()
        NSColor.white.setFill()
        door.fill()
        NSGraphicsContext.restoreGraphicsState()

        color(0xD97706).setFill()
        NSBezierPath(ovalIn: NSRect(x: 340, y: 482, width: 36, height: 36)).fill()  // knob
    }
}
