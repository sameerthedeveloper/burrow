import BurrowCore
import SwiftUI

/// One layer of the cross-section, whatever it stands for.
struct StrataLayer: Identifiable {
    let id: String
    let title: String
    let bytes: Int64
    let color: Color
    let darkText: Bool
    let pattern: Pattern
}

/// A soil cross-section. Each layer is as tall as the space it takes.
///
/// `reveal` digs the column open top to bottom after a scan. `progress` carries
/// layers from `before` to `after` once items are removed; the emptied ground
/// opens up above what is left. Both animate through `animatableData`.
struct StrataColumn: View, Animatable {
    let before: [StrataLayer]
    let after: [StrataLayer]
    @Binding var focus: String?
    var progress: Double
    var reveal: Double

    @State private var hovered: String?

    var animatableData: AnimatablePair<Double, Double> {
        get { .init(progress, reveal) }
        set { (progress, reveal) = (newValue.first, newValue.second) }
    }

    private struct Layer {
        let source: StrataLayer
        let bytes: Int64
        let top: CGFloat
        let bottom: CGFloat
        let index: Int
        var height: CGFloat { bottom - top }
    }

    private func layout(height: CGFloat) -> [Layer] {
        let afterBytes = Dictionary(uniqueKeysWithValues: after.map { ($0.id, $0.bytes) })
        let shown: [(StrataLayer, Double, Double)] = before.map { b in
            let a = Double(afterBytes[b.id] ?? 0)
            let start = Double(b.bytes)
            return (b, start + (a - start) * progress, start)
        }
        let beforeTotal = shown.reduce(0) { $0 + $1.2 }
        let shownTotal = shown.reduce(0) { $0 + $1.1 }
        guard beforeTotal > 0, shownTotal > 0.5 else { return [] }

        // Freed space opens up as air above the remaining ground.
        let occupied = height * (0.2 + 0.8 * CGFloat(shownTotal / beforeTotal))
        let minH = shown.map { CGFloat(52 * min(1, $0.1 / max($0.2, 1))) }
        let free = max(0, occupied - minH.reduce(0, +))
        var y = height - occupied
        return shown.enumerated().map { i, s in
            let h = minH[i] + free * CGFloat(s.1 / shownTotal)
            defer { y += h }
            return Layer(source: s.0, bytes: Int64(s.1), top: y, bottom: y + h, index: i)
        }
    }

    /// Uneven seam between layers so the edge reads as ground, not a chart bar.
    private static func seam(_ x: CGFloat, _ y: CGFloat, _ i: Int, flat: Bool) -> CGFloat {
        if flat { return y }
        let f = Double(i)
        return y + CGFloat(3.2 * sin(Double(x) / 15 + f * 1.7) + 1.4 * sin(Double(x) / 5.5 + f))
    }

    var body: some View {
        GeometryReader { geo in
            let layers = layout(height: geo.size.height)
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    for l in layers {
                        let path = Path { p in
                            let last = l.index == layers.count - 1
                            p.move(to: CGPoint(x: 0, y: Self.seam(0, l.top, l.index, flat: false)))
                            for x in stride(from: CGFloat(0), through: size.width, by: 3) {
                                p.addLine(to: CGPoint(x: x, y: Self.seam(x, l.top, l.index, flat: false)))
                            }
                            for x in stride(from: size.width, through: 0, by: -3) {
                                p.addLine(to: CGPoint(x: x, y: Self.seam(x, l.bottom, l.index + 1, flat: last)))
                            }
                            p.closeSubpath()
                        }
                        let dim = focus != nil && focus != l.source.id
                        var c = ctx
                        c.opacity = dim ? 0.38 : 1
                        c.fill(path, with: .color(l.source.color))
                        c.clip(to: path)
                        Self.texture(&c, l.source, rect: CGRect(x: 0, y: l.top - 6, width: size.width, height: l.height + 12))
                        if hovered == l.source.id { c.fill(path, with: .color(.white.opacity(0.14))) }
                    }
                }

                ForEach(layers, id: \.source.id) { l in
                    Button {
                        withAnimation(.smooth(duration: 0.28)) { focus = focus == l.source.id ? nil : l.source.id }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l.source.title)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(2)
                            Text(formatBytes(l.bytes))
                                .font(Theme.serif(15))
                                .monospacedDigit()
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .glassSurface(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.horizontal, 10)
                        .opacity(Double(min(1, max(0, (l.height - 34) / 14))))
                        .frame(width: w, height: max(l.height, 1), alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in hovered = inside ? l.source.id : (hovered == l.source.id ? nil : hovered) }
                    .offset(y: l.top)
                    .accessibilityLabel("\(l.source.title), \(formatBytes(l.bytes))")
                    .accessibilityAddTraits(focus == l.source.id ? .isSelected : [])
                }
            }
            .mask(alignment: .top) {
                Rectangle().frame(height: geo.size.height * reveal)
            }
        }
    }

    private static func texture(_ c: inout GraphicsContext, _ cat: StrataLayer, rect: CGRect) {
        let ink: Color = cat.darkText ? .black.opacity(0.16) : .white.opacity(0.16)
        switch cat.pattern {
        case .dots, .bigDots:
            let step: CGFloat = cat.pattern == .dots ? 9 : 16
            let r: CGFloat = cat.pattern == .dots ? 1.1 : 2.2
            var row = 0
            for y in stride(from: rect.minY, through: rect.maxY, by: step) {
                let off = row.isMultiple(of: 2) ? 0 : step / 2
                for x in stride(from: rect.minX + off, through: rect.maxX, by: step) {
                    c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(ink))
                }
                row += 1
            }
        case .diagonal, .cross:
            let path = Path { p in
                for x in stride(from: rect.minX - rect.height, through: rect.maxX, by: 12) {
                    p.move(to: CGPoint(x: x, y: rect.maxY))
                    p.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
                    if cat.pattern == .cross {
                        p.move(to: CGPoint(x: x, y: rect.minY))
                        p.addLine(to: CGPoint(x: x + rect.height, y: rect.maxY))
                    }
                }
            }
            c.stroke(path, with: .color(ink), lineWidth: 1)
        case .lines:
            let path = Path { p in
                for y in stride(from: rect.minY + 5, through: rect.maxY, by: 8) {
                    p.move(to: CGPoint(x: rect.minX, y: y))
                    p.addLine(to: CGPoint(x: rect.maxX, y: y))
                }
            }
            c.stroke(path, with: .color(ink), lineWidth: 1)
        }
    }
}

/// Before a scan the ground is an outline. While scanning, the seams drift
/// and a band of light passes down through it.
struct EmptyStrata: View {
    var scanning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !scanning || reduceMotion)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let n = 6
                let drift = scanning ? t * 1.1 : 0
                for i in 0..<n {
                    let y = size.height * CGFloat(i) / CGFloat(n)
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: y))
                    for x in stride(from: CGFloat(0), through: size.width, by: 3) {
                        p.addLine(to: CGPoint(x: x, y: y + CGFloat(3 * sin(Double(x) / 15 + Double(i) * 1.7 + drift))))
                    }
                    ctx.stroke(p, with: .color(Theme.rule), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                if scanning {
                    let pos = CGFloat((t * 0.28).truncatingRemainder(dividingBy: 1.0)) * (size.height + 160) - 80
                    let band = CGRect(x: 0, y: pos - 80, width: size.width, height: 160)
                    ctx.fill(
                        Path(band),
                        with: .linearGradient(
                            Gradient(colors: [.clear, Theme.moss.opacity(0.22), .clear]),
                            startPoint: CGPoint(x: 0, y: band.minY), endPoint: CGPoint(x: 0, y: band.maxY)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
