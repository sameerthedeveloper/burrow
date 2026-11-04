// Draws the Burrow app icon: a soil cross-section with a burrow mouth.
// Usage: swift scripts/make_icon.swift   → writes Assets/AppIcon.icns and Assets/AppIcon.png
import AppKit

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

/// Draws on a 1024×1024 canvas, y pointing up.
func draw(_ g: CGContext) {
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)

    g.saveGState()
    g.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: rgb(0x000000, 0.35))
    g.addPath(shape)
    g.setFillColor(rgb(0x5A4636))
    g.fillPath()
    g.restoreGState()

    g.saveGState()
    g.addPath(shape)
    g.clip()

    // Layers from the surface down: (colour, thickness share, hatch)
    let layers: [(UInt32, CGFloat, Int)] = [
        (0x6B8F5E, 0.15, 0),  // moss
        (0xCDB98A, 0.19, 1),  // sandstone
        (0xC49A3A, 0.22, 2),  // ochre
        (0xA5533A, 0.22, 3),  // rust
        (0x5A4636, 0.22, 4),  // peat
    ]
    var top = body.maxY
    for (i, l) in layers.enumerated() {
        let bottom = i == layers.count - 1 ? body.minY - 10 : top - body.height * l.1
        let path = CGMutablePath()
        func seam(_ x: CGFloat, _ y: CGFloat, _ k: Int) -> CGFloat {
            y + 9 * sin(x / 70 + CGFloat(k) * 1.9) + 4 * sin(x / 23 + CGFloat(k))
        }
        path.move(to: CGPoint(x: body.minX - 10, y: i == 0 ? top + 20 : seam(body.minX, top, i)))
        for x in stride(from: body.minX, through: body.maxX + 10, by: 6) {
            path.addLine(to: CGPoint(x: x, y: i == 0 ? top + 20 : seam(x, top, i)))
        }
        for x in stride(from: body.maxX + 10, through: body.minX - 10, by: -6) {
            path.addLine(to: CGPoint(x: x, y: seam(x, bottom, i + 1)))
        }
        path.closeSubpath()
        g.addPath(path)
        g.setFillColor(rgb(l.0))
        g.fillPath()

        // Texture
        g.saveGState()
        g.addPath(path)
        g.clip()
        let ink = (l.0 == 0xCDB98A || l.0 == 0xC49A3A) ? rgb(0x000000, 0.12) : rgb(0xFFFFFF, 0.13)
        g.setFillColor(ink)
        g.setStrokeColor(ink)
        g.setLineWidth(3)
        switch l.2 {
        case 1, 2:
            var row = 0
            for y in stride(from: bottom, through: top, by: 34) {
                for x in stride(from: body.minX + (row % 2 == 0 ? 0 : 17), through: body.maxX, by: 34) {
                    g.fillEllipse(in: CGRect(x: x, y: y, width: l.2 == 1 ? 5 : 8, height: l.2 == 1 ? 5 : 8))
                }
                row += 1
            }
        case 3:
            for x in stride(from: body.minX - 400, through: body.maxX, by: 40) {
                g.move(to: CGPoint(x: x, y: bottom))
                g.addLine(to: CGPoint(x: x + 400, y: top))
            }
            g.strokePath()
        case 4:
            for y in stride(from: bottom + 14, through: top, by: 26) {
                g.move(to: CGPoint(x: body.minX, y: y))
                g.addLine(to: CGPoint(x: body.maxX, y: y))
            }
            g.strokePath()
        default: break
        }
        g.restoreGState()
        top = bottom
    }

    // Burrow mouth, in the ochre/rust band.
    let cx: CGFloat = 575, cy: CGFloat = 470
    // soft lip of soil above the hole
    g.setFillColor(rgb(0xFFFFFF, 0.20))
    g.fillEllipse(in: CGRect(x: cx - 160, y: cy - 78, width: 320, height: 200))
    g.setFillColor(rgb(0x1B120C))
    g.fillEllipse(in: CGRect(x: cx - 148, y: cy - 100, width: 296, height: 190))
    // depth
    let grad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [rgb(0x000000, 0.0), rgb(0x000000, 0.55)] as CFArray, locations: [0, 1])!
    g.saveGState()
    g.addEllipse(in: CGRect(x: cx - 148, y: cy - 100, width: 296, height: 190))
    g.clip()
    g.drawLinearGradient(grad, start: CGPoint(x: cx, y: cy + 90), end: CGPoint(x: cx, y: cy - 100), options: [])
    g.restoreGState()
    // two eyes in the dark: the mole
    g.setFillColor(rgb(0xF6F7F3))
    g.fillEllipse(in: CGRect(x: cx - 62, y: cy - 8, width: 30, height: 36))
    g.fillEllipse(in: CGRect(x: cx + 32, y: cy - 8, width: 30, height: 36))
    g.setFillColor(rgb(0x1B120C))
    g.fillEllipse(in: CGRect(x: cx - 52, y: cy + 2, width: 14, height: 18))
    g.fillEllipse(in: CGRect(x: cx + 42, y: cy + 2, width: 14, height: 18))
    // pebbles
    for (x, y, r) in [(cx - 205, cy - 92, 22), (cx + 195, cy - 70, 16), (cx + 150, cy + 100, 12)] as [(CGFloat, CGFloat, CGFloat)] {
        g.setFillColor(rgb(0x8E9A92))
        g.fillEllipse(in: CGRect(x: x, y: y, width: r * 2, height: r * 1.6))
    }
    g.restoreGState()

    // edge highlight
    g.addPath(shape)
    g.setStrokeColor(rgb(0xFFFFFF, 0.18))
    g.setLineWidth(3)
    g.strokePath()
}

func png(_ size: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    ctx.cgContext.interpolationQuality = .high
    draw(ctx.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let root = URL(fileURLWithPath: fm.currentDirectoryPath)
let assets = root.appendingPathComponent("Assets")
let set = assets.appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: set)
try fm.createDirectory(at: set, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    try png(base).write(to: set.appendingPathComponent("icon_\(base)x\(base).png"))
    try png(base * 2).write(to: set.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try png(1024).write(to: assets.appendingPathComponent("AppIcon.png"))

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", assets.appendingPathComponent("AppIcon.icns").path]
try p.run()
p.waitUntilExit()
try? fm.removeItem(at: set)
print(p.terminationStatus == 0 ? "Wrote Assets/AppIcon.icns and Assets/AppIcon.png" : "iconutil failed")
