//
//  LimitColorMath.swift
//  UsageBar
//
//  Hex parsing and the usage-tier shades derived from a limit's one base color.
//

import Foundation

/// Which colors a provider's limits use
enum LimitPalette: String, Codable, CaseIterable {
    /// The provider's company colors (the default)
    case brand
    /// The original UsageBar colors, each limit with its own hand-picked three shades
    case classic
    /// The user's own base color per limit, starting from the brand colors
    case custom
}

enum LimitColorMath {
    /// sRGB components, each 0...1
    struct RGB: Equatable {
        var red: Double
        var green: Double
        var blue: Double
    }

    /// How close a limit is to running out; the ring deepens as it climbs
    enum Tier: Equatable {
        case normal, warning, critical

        /// Same thresholds as the classic palette: 70% warns, 90% is critical
        init(percentage: Double) {
            self = percentage < 70 ? .normal : percentage < 90 ? .warning : .critical
        }
    }

    /// Parses `#RRGGBB`, `RRGGBB` or `#RGB` (case-insensitive, surrounding spaces ignored)
    static func rgb(fromHex text: String) -> RGB? {
        var hex = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") { hex.removeFirst() }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        return RGB(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    /// `#RRGGBB`, uppercase
    static func hex(from rgb: RGB) -> String {
        func byte(_ component: Double) -> Int { Int((min(1, max(0, component)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(rgb.red), byte(rgb.green), byte(rgb.blue))
    }

    /// The base color at `.normal`; deeper and richer at `.warning`, deeper still at `.critical`,
    /// so a ring keeps its color family while still reading as "running low"
    static func shade(_ base: RGB, tier: Tier) -> RGB {
        let (brightnessScale, saturationScale): (Double, Double)
        switch tier {
        case .normal: return base
        case .warning: (brightnessScale, saturationScale) = (0.78, 1.15)
        case .critical: (brightnessScale, saturationScale) = (0.58, 1.3)
        }
        var hsb = toHSB(base)
        hsb.brightness *= brightnessScale
        hsb.saturation = min(1, hsb.saturation * saturationScale)
        return fromHSB(hsb)
    }

    // MARK: - HSB

    struct HSB: Equatable {
        var hue: Double
        var saturation: Double
        var brightness: Double
    }

    static func toHSB(_ rgb: RGB) -> HSB {
        let maxC = max(rgb.red, rgb.green, rgb.blue)
        let minC = min(rgb.red, rgb.green, rgb.blue)
        let delta = maxC - minC
        var hue = 0.0
        if delta > 0 {
            if maxC == rgb.red {
                hue = ((rgb.green - rgb.blue) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxC == rgb.green {
                hue = (rgb.blue - rgb.red) / delta + 2
            } else {
                hue = (rgb.red - rgb.green) / delta + 4
            }
            hue /= 6
            if hue < 0 { hue += 1 }
        }
        return HSB(hue: hue, saturation: maxC == 0 ? 0 : delta / maxC, brightness: maxC)
    }

    static func fromHSB(_ hsb: HSB) -> RGB {
        let h = (hsb.hue.truncatingRemainder(dividingBy: 1)) * 6
        let c = hsb.brightness * hsb.saturation
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        let m = hsb.brightness - c
        let (r, g, b): (Double, Double, Double)
        switch h {
        case ..<1: (r, g, b) = (c, x, 0)
        case ..<2: (r, g, b) = (x, c, 0)
        case ..<3: (r, g, b) = (0, c, x)
        case ..<4: (r, g, b) = (0, x, c)
        case ..<5: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return RGB(red: r + m, green: g + m, blue: b + m)
    }
}
