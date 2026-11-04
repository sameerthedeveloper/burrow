// Draws the DMG window background (660×400 px).
// Usage: swift scripts/make_dmg_background.swift → Assets/dmg-background.png
import AppKit

let W: CGFloat = 660, H: CGFloat = 400

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func serif(_ size: CGFloat) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: .semibold)
    guard let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: size) else { return base }
    return f
}

/// Top-left origin, points.
func draw(_ g: CGContext) {
    rgb(0xE9ECE6).setFill()
    g.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // Ground: strata along the bottom edge.
    let bands: [(UInt32, CGFloat)] = [(0x6B8F5E, 330), (0xCDB98A, 346), (0xC49A3A, 361), (0xA5533A, 375), (0x5A4636, 388)]
    for (i, b) in bands.enumerated() {
        let p = CGMutablePath()
        func seam(_ x: CGFloat, _ k: Int) -> CGFloat { b.1 + 3.2 * sin(x / 22 + CGFloat(k) * 1.7) + 1.4 * sin(x / 7 + CGFloat(k)) }
        p.move(to: CGPoint(x: 0, y: H))
        p.addLine(to: CGPoint(x: 0, y: seam(0, i)))
        for x in stride(from: CGFloat(0), through: W, by: 3) { p.addLine(to: CGPoint(x: x, y: seam(x, i))) }
        p.addLine(to: CGPoint(x: W, y: H))
        p.closeSubpath()
        g.addPath(p)
        g.setFillColor(rgb(b.0).cgColor)
        g.fillPath()
        // dotted texture
        g.saveGState()
        g.addPath(p)
        g.clip()
        g.setFillColor(i % 2 == 0 ? NSColor.white.withAlphaComponent(0.16).cgColor : NSColor.black.withAlphaComponent(0.12).cgColor)
        for y in stride(from: b.1, through: H, by: 9) {
            for x in stride(from: CGFloat(i % 2 == 0 ? 0 : 4), through: W, by: 9) {
                g.fillEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
        g.restoreGState()
    }

    // Text
    let ink = rgb(0x232A25), soft = rgb(0x55605A)
    NSAttributedString(string: "Burrow", attributes: [.font: serif(34), .foregroundColor: ink])
        .draw(at: CGPoint(x: 40, y: 30))
    NSAttributedString(string: "Drag Burrow into Applications to install.", attributes: [
        .font: NSFont.systemFont(ofSize: 14), .foregroundColor: soft,
    ]).draw(at: CGPoint(x: 42, y: 78))
    let note = "First launch: right-click Burrow, then choose Open."
    let noteAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: soft]
    let size = NSAttributedString(string: note, attributes: noteAttrs).size()
    NSAttributedString(string: note, attributes: noteAttrs).draw(at: CGPoint(x: (W - size.width) / 2, y: 296))

    // Tunnel arrow from the app (x≈180) to Applications (x≈480), icon centres at y≈200.
    let start = CGPoint(x: 262, y: 196), end = CGPoint(x: 398, y: 196)
    let arc = CGMutablePath()
    arc.move(to: start)
    arc.addQuadCurve(to: end, control: CGPoint(x: 330, y: 150))
    g.saveGState()
    g.setStrokeColor(rgb(0x3F6B45).cgColor)
    g.setLineWidth(3)
    g.setLineCap(.round)
    g.setLineDash(phase: 0, lengths: [2, 9])
    g.addPath(arc)
    g.strokePath()
    g.restoreGState()
    // arrowhead, tangent at the end of the curve
    let tangent = CGPoint(x: end.x - 330, y: end.y - 150)
    let len = hypot(tangent.x, tangent.y)
    let u = CGPoint(x: tangent.x / len, y: tangent.y / len)
    let n = CGPoint(x: -u.y, y: u.x)
    let tip = CGPoint(x: end.x + u.x * 6, y: end.y + u.y * 6)
    let head = CGMutablePath()
    head.move(to: tip)
    head.addLine(to: CGPoint(x: tip.x - u.x * 14 + n.x * 8, y: tip.y - u.y * 14 + n.y * 8))
    head.addLine(to: CGPoint(x: tip.x - u.x * 14 - n.x * 8, y: tip.y - u.y * 14 - n.y * 8))
    head.closeSubpath()
    g.addPath(head)
    g.setFillColor(rgb(0x3F6B45).cgColor)
    g.fillPath()
}

func rep(scale: Int) -> NSBitmapImageRep {
    let r = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(W) * scale, pixelsHigh: Int(H) * scale, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    r.size = NSSize(width: W, height: H)
    let cg = NSGraphicsContext(bitmapImageRep: r)!.cgContext
    cg.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    cg.translateBy(x: 0, y: H)
    cg.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    draw(cg)
    NSGraphicsContext.restoreGraphicsState()
    return r
}

// A single 1x image: Finder on current macOS ignores the Retina half of a two-image TIFF and
// draws the larger one at full size, so one image whose pixels equal its points is the safe choice.
let fm = FileManager.default
let assets = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("Assets")
try rep(scale: 1).representation(using: .png, properties: [:])!.write(to: assets.appendingPathComponent("dmg-background.png"))
print("Wrote Assets/dmg-background.png")
