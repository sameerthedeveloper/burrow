import SwiftUI

// Same soil, top to bottom, as the app icon.
private let soil: [UInt32] = [0x6B8F5E, 0xCDB98A, 0xC49A3A, 0xA5533A, 0x5A4636]

// Seconds from the start of the intro.
private let pour = 1.7
private let drain = 3.35
private let end = 4.6

private func ramp(_ t: Double, _ from: Double, _ to: Double) -> Double { min(1, max(0, (t - from) / (to - from))) }
private func ease(_ v: Double) -> Double { v * v * (3 - 2 * v) }

/// Repeatable noise, so every frame draws the same grains.
private func noise(_ n: Double) -> Double {
    let s = sin(n * 127.1) * 43758.5453
    return s - s.rounded(.down)
}

private func oval(_ c: inout GraphicsContext, _ x: Double, _ y: Double, _ a: Double, _ b: Double, _ color: Color) {
    c.fill(Path(ellipseIn: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2)), with: .color(color))
}

/// Sand pours in and piles up, the mole looks out, then the floor gives way.
struct IntroView: View {
    let done: () -> Void
    @State private var start = Date()
    @State private var bank: Image?

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(start)
                Canvas { ctx, size in
                    guard let bank else { return }
                    Self.frame(&ctx, ctx.resolve(bank), size, t)
                }
            }
            .onAppear {
                // Painted once; each frame only moves pieces of it.
                let renderer = ImageRenderer(content: SoilBank().frame(width: geo.size.width, height: geo.size.height))
                renderer.scale = 2
                bank = renderer.cgImage.map { Image(decorative: $0, scale: 2) }
                start = Date()
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Text("Click to skip")
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(.black.opacity(0.65), in: Capsule())
                .padding(14)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: done)
        .onExitCommand(perform: done)
        .task {
            try? await Task.sleep(for: .seconds(end))
            if !Task.isCancelled { done() }
        }
        .accessibilityElement()
        .accessibilityLabel("Skip introduction")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, done)
    }

    private static func frame(
        _ c: inout GraphicsContext, _ bank: GraphicsContext.ResolvedImage, _ size: CGSize, _ t: Double
    ) {
        let w = size.width, h = size.height
        let full = CGRect(origin: .zero, size: size)

        if t < drain {
            // The pile rises while three streams heap mounds under themselves.
            let p = ramp(t, 0.15, pour)
            let streams = [0.22, 0.55, 0.82].map { $0 * w }
            func surface(_ x: Double) -> Double {
                let heap = streams.reduce(0) { max($0, 1 - abs(x - $1) / (w * 0.28)) }
                return h - ease(p) * (h + 40) - heap * h * 0.22 * sin(p * .pi) + 3 * sin(x / 11 + t * 9) * (1 - p)
            }
            var pile = Path()
            pile.move(to: CGPoint(x: 0, y: h))
            for x in stride(from: 0, through: w + 6, by: 6) { pile.addLine(to: CGPoint(x: x, y: surface(x))) }
            pile.addLine(to: CGPoint(x: w, y: h))
            var clipped = c
            clipped.clip(to: pile)
            clipped.draw(bank, in: full)

            if t < pour {
                for (s, sx) in streams.enumerated() {
                    for i in 0..<150 {
                        let fall = (t * 1.5 + noise(Double(i + s * 300))).truncatingRemainder(dividingBy: 1)
                        let y = fall * fall * max(0, surface(sx))
                        let spread = (noise(Double(i + s * 97)) - 0.5) * (10 + fall * 34)
                        c.fill(
                            Path(CGRect(x: sx + spread, y: y, width: 2 + noise(Double(i)) * 2, height: 3 + fall * 9)),
                            with: .color(Color(hex: soil[(s + 1 + i % 2) % soil.count])))
                    }
                }
            }
            burrow(&c, w, h, t)
            return
        }

        // The floor gives way: the middle drains first and the collapse spreads outwards.
        let col = 6.0
        for (n, x) in stride(from: 0, to: w, by: col).enumerated() {
            let wait = abs(x - w / 2) / w * 0.55 + noise(Double(n)) * 0.09
            let k = max(0, t - drain - wait)
            let y = k * k * h * 2.6
            if y >= h { continue }
            var slice = c
            slice.clip(to: Path(CGRect(x: x, y: y, width: col + 0.5, height: h)))
            slice.draw(bank, in: full.offsetBy(dx: 0, dy: y))
            if k == 0 { continue }
            // Grains torn loose above the falling face.
            for i in 0..<3 {
                let lag = noise(Double(n * 3 + i))
                c.fill(
                    Path(CGRect(x: x + lag * col, y: y * (0.45 + lag * 0.5) - 4, width: 2 + lag * 2, height: 3 + lag * 5)),
                    with: .color(Color(hex: soil[(n + i) % soil.count])))
            }
        }
    }

    /// A hole opens, eyes come up, look around, blink and duck away.
    private static func burrow(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
        let open = ease(ramp(t, 1.65, 1.95)) * (1 - ease(ramp(t, 3.1, 3.35)))
        if open == 0 { return }
        let rx = min(160, w * 0.35) * open
        let ry = rx * 0.64
        let x = w / 2, y = h / 2

        // Spoil heaped round the mouth.
        oval(&c, x, y - ry * 0.2, rx * 1.13, ry * 1.12, Color(hex: 0xFFECBE).opacity(0.22))
        for i in 0..<46 {
            let a = Double(i) / 46 * .pi * 2
            let d = 1.04 + noise(Double(i + 41)) * 0.22
            oval(
                &c, x + cos(a) * rx * d, y + sin(a) * ry * d,
                2 + noise(Double(i + 43)) * 6 * open, 2 + noise(Double(i + 47)) * 4 * open,
                Color(hex: soil[2 + i % 2]))
        }
        let mouth = Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        c.fill(
            mouth,
            with: .linearGradient(
                Gradient(colors: [Color(hex: 0x241710), Color(hex: 0x070504)]),
                startPoint: CGPoint(x: x, y: y - ry), endPoint: CGPoint(x: x, y: y + ry)))

        var inside = c
        inside.clip(to: mouth)
        let rise = ease(ramp(t, 1.9, 2.2)) * (1 - ease(ramp(t, 2.85, 3.1)))
        let ey = y - ry * 0.08 + (1 - rise) * ry * 1.4
        let look = sin(ramp(t, 2.25, 2.7) * .pi * 2) * rx * 0.04
        let blink = 1 - max(0, 1 - abs(t - 2.75) / 0.08) * 0.9
        for side in [-1.0, 1.0] {
            let ex = x + side * rx * 0.32
            oval(&inside, ex, ey, rx * 0.1, rx * 0.12 * blink, Color(hex: 0xF6F7F3))
            oval(&inside, ex + look, ey, rx * 0.047, rx * 0.06 * blink, Color(hex: 0x1B120C))
            oval(&inside, ex + look + rx * 0.015, ey - rx * 0.025 * blink, rx * 0.014, rx * 0.014 * blink, .white)
        }
    }
}

/// The whole bank of soil: wavy strata, loose grain and pebbles.
struct SoilBank: View {
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            for (i, hex) in soil.enumerated() {
                var band = Path()
                band.move(to: CGPoint(x: 0, y: h))
                for x in stride(from: 0, through: w + 8, by: 8) {
                    let y = i == 0
                        ? 0 : h / Double(soil.count) * Double(i) + 9 * sin(x / 70 + Double(i) * 1.9) + 4 * sin(x / 23 + Double(i))
                    band.addLine(to: CGPoint(x: x, y: y))
                }
                band.addLine(to: CGPoint(x: w, y: h))
                c.fill(band, with: .color(Color(hex: hex)))
            }

            for i in 0..<Int(min(40000, w * h / 22)) {
                let n = Double(i)
                let color = noise(n + 0.3) < 0.55
                    ? Color(hex: 0x1E1208).opacity(0.1 + noise(n + 5) * 0.25)
                    : Color(hex: 0xFFF4D6).opacity(0.08 + noise(n + 9) * 0.22)
                let s = 1 + noise(n + 2) * 2
                c.fill(Path(CGRect(x: noise(n) * w, y: noise(n + 0.7) * h, width: s, height: s)), with: .color(color))
            }

            for i in 0..<60 {
                let n = Double(i)
                let x = noise(n + 11) * w
                let y = h * 0.1 + noise(n + 23) * h * 0.9
                let r = 3 + pow(noise(n + 31), 3) * 11
                oval(&c, x, y + 2, r, r * 0.75, .black.opacity(0.28))
                oval(&c, x, y, r, r * 0.75, Color(hex: 0x8E9A92))
                oval(&c, x, y - r * 0.25, r * 0.55, r * 0.35, .white.opacity(0.18))
            }
        }
    }
}
