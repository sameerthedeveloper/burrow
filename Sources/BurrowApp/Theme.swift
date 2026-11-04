import AppKit
import BurrowCore
import SwiftUI

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(
            nsColor: NSColor(name: nil) {
                $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                    ? NSColor(hex: dark) : NSColor(hex: light)
            })
    }
}

/// Palette taken from a soil profile: mineral greys and greens for the surface,
/// ochre, clay and peat for the layers.
enum Theme {
    static let ground = Color(light: 0xE9ECE6, dark: 0x1C211D)
    static let panel = Color(light: 0xF6F7F3, dark: 0x252B27)
    static let ink = Color(light: 0x232A25, dark: 0xE6E9E2)
    static let inkSoft = Color(light: 0x5C665F, dark: 0xA3ACA5)
    static let rule = Color(light: 0xC9CEC5, dark: 0x3A423C)
    static let moss = Color(light: 0x3F6B45, dark: 0x7FB086)
    static let ember = Color(light: 0xB8432B, dark: 0xE2806A)

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

enum Pattern { case dots, diagonal, cross, lines, bigDots }

extension BurrowCore.Category {
    var layerColor: Color {
        switch self {
        case .appCaches: Color(hex: 0xC49A3A)
        case .developer: Color(hex: 0x5D6B78)
        case .packageManagers: Color(hex: 0x6B8F5E)
        case .projects: Color(hex: 0x5A4636)
        case .leftovers: Color(hex: 0xA5533A)
        case .logs: Color(hex: 0xCDB98A)
        case .downloads: Color(hex: 0x8E9A92)
        }
    }

    /// Light layers need dark text.
    var layerTextIsDark: Bool { self == .logs || self == .appCaches }

    var pattern: Pattern {
        switch self {
        case .appCaches: .dots
        case .developer: .diagonal
        case .packageManagers: .cross
        case .projects: .lines
        case .leftovers: .bigDots
        case .logs: .lines
        case .downloads: .diagonal
        }
    }
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }
}
