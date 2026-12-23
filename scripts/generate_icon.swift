import AppKit
import CoreGraphics

@main
struct GenerateIcon {
    static func main() {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            fputs("Usage: generate_icon <iconset-dir> <preview-png>\n", stderr)
            exit(2)
        }
        let iconsetDir = URL(fileURLWithPath: args[1], isDirectory: true)
        let previewPath = URL(fileURLWithPath: args[2])

        try? FileManager.default.removeItem(at: iconsetDir)
        try! FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

        let sizes: [(name: String, px: Int)] = [
            ("icon_16x16.png", 16),
            ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32),
            ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128),
            ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256),
            ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512),
            ("icon_512x512@2x.png", 1024)
        ]

        for entry in sizes {
            let data = renderIconPNG(size: entry.px)
            try! data.write(to: iconsetDir.appendingPathComponent(entry.name))
            if entry.px == 512 && entry.name == "icon_512x512.png" {
                try! data.write(to: previewPath)
            }
        }
        print("Generated iconset at \(iconsetDir.path)")
    }

    static func renderIconPNG(size: Int) -> Data {
        let s = CGFloat(size)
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
        ) else { exit(1) }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }

        ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        // macOS Big Sur / Sonoma / Sequoia standard icon inset (~10% padding for squircle canvas)
        let pad = s * 0.098
        let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
        let radius = rect.width * 0.225
        let squircle = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        // Soft drop shadow
        ctx.saveGState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = s * 0.035
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.016)
        shadow.set()
        NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.13, alpha: 1.0).setFill()
        squircle.fill()
        ctx.restoreGState()

        // Clipped dark metallic obsidian background gradient
        ctx.saveGState()
        squircle.addClip()

        let bgGrad = NSGradient(colors: [
            NSColor(calibratedRed: 0.14, green: 0.17, blue: 0.22, alpha: 1.0),
            NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.12, alpha: 1.0),
            NSColor(calibratedRed: 0.05, green: 0.06, blue: 0.09, alpha: 1.0)
        ], atLocations: [0.0, 0.55, 1.0], colorSpace: .deviceRGB)
        bgGrad?.draw(in: rect, angle: -90)

        // Subtle emerald radial glow behind lightning bolt
        let glowCenter = CGPoint(x: s * 0.5, y: s * 0.50)
        let glowColors = [
            NSColor(calibratedRed: 0.20, green: 0.83, blue: 0.60, alpha: 0.30).cgColor,
            NSColor(calibratedRed: 0.20, green: 0.83, blue: 0.60, alpha: 0.0).cgColor
        ] as CFArray
        if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
            ctx.drawRadialGradient(glow, startCenter: glowCenter, startRadius: 0, endCenter: glowCenter, endRadius: rect.width * 0.48, options: [])
        }

        // Precision circular power gauge ring (subtle)
        let ringRect = rect.insetBy(dx: rect.width * 0.13, dy: rect.width * 0.13)
        let ringPath = NSBezierPath(ovalIn: ringRect)
        NSColor.white.withAlphaComponent(0.08).setStroke()
        ringPath.lineWidth = max(1.0, s * 0.022)
        ringPath.stroke()

        // Active emerald power arc (from top clockwise ~260 deg)
        let arcPath = NSBezierPath()
        let center = NSPoint(x: s * 0.5, y: s * 0.5)
        let arcRadius = ringRect.width * 0.5
        arcPath.appendArc(withCenter: center, radius: arcRadius, startAngle: 90, endAngle: -165, clockwise: true)
        arcPath.lineCapStyle = .round
        arcPath.lineWidth = max(1.2, s * 0.026)
        NSColor(calibratedRed: 0.20, green: 0.83, blue: 0.60, alpha: 0.85).setStroke()
        arcPath.stroke()

        // Crisp lightning bolt mark (normalized coordinates inside rect)
        let bolt = NSBezierPath()
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + rect.width * nx, y: rect.minY + rect.height * ny)
        }
        bolt.move(to: pt(0.555, 0.785))
        bolt.line(to: pt(0.325, 0.470))
        bolt.line(to: pt(0.495, 0.470))
        bolt.line(to: pt(0.445, 0.215))
        bolt.line(to: pt(0.675, 0.530))
        bolt.line(to: pt(0.505, 0.530))
        bolt.close()

        ctx.saveGState()
        let boltShadow = NSShadow()
        boltShadow.shadowColor = NSColor(calibratedRed: 0.20, green: 0.83, blue: 0.60, alpha: 0.55)
        boltShadow.shadowBlurRadius = s * 0.045
        boltShadow.shadowOffset = .zero
        boltShadow.set()

        let boltGrad = NSGradient(
            starting: NSColor(calibratedRed: 0.43, green: 0.96, blue: 0.72, alpha: 1.0),
            ending: NSColor(calibratedRed: 0.13, green: 0.77, blue: 0.53, alpha: 1.0)
        )
        boltGrad?.draw(in: bolt, angle: -90)
        ctx.restoreGState()

        ctx.restoreGState()

        // Inner top-rim highlight border on squircle
        let borderRect = rect.insetBy(dx: max(0.5, s * 0.004), dy: max(0.5, s * 0.004))
        let borderPath = NSBezierPath(roundedRect: borderRect, xRadius: radius - 0.5, yRadius: radius - 0.5)
        NSColor.white.withAlphaComponent(0.16).setStroke()
        borderPath.lineWidth = max(0.8, s * 0.008)
        borderPath.stroke()

        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }
}
