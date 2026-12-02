//
//  LimitColors.swift
//  UsageBar
//
//  Per-provider palettes: brand colors, the classic UsageBar colors, or the user's own.
//

import AppKit
import SwiftUI

extension LimitType {
    /// Base color in the provider's company palette, two easily told apart shades per provider
    var brandHex: String {
        switch self {
        // Anthropic: clay and kraft, with sky, olive and fig accents
        case .fiveHour: "#D97757"
        case .sevenDay: "#D4A27F"
        case .opusWeekly: "#6A9BCC"
        case .sonnetWeekly: "#788C5D"
        case .extraUsage: "#C46686"
        // OpenAI: green and a slate blue, amber credits
        case .codexPrimary: "#10A37F"
        case .codexSecondary: "#7B8CDE"
        case .codexExtraUsage: "#E8A33D"
        // Gemini: blue and violet from the sparkle; Antigravity's other models in its rose and a gold
        case .geminiFiveHour: "#4796E3"
        case .geminiWeekly: "#9177C7"
        case .antigravityThirdPartyFiveHour: "#CA6673"
        case .antigravityThirdPartyWeekly: "#E3A857"
        }
    }

    /// The classic palette's color at low usage, for swatches
    var classicColor: NSColor {
        switch self {
        case .fiveHour: UsageColorScheme.classicFiveHourColor(0)
        case .sevenDay: UsageColorScheme.classicSevenDayColor(0)
        case .opusWeekly: UsageColorScheme.classicOpusWeeklyColor(0)
        case .sonnetWeekly: UsageColorScheme.classicSonnetWeeklyColor(0)
        case .extraUsage: UsageColorScheme.classicExtraUsageColor(0)
        case .codexPrimary: UsageColorScheme.classicCodexPrimaryColor(0)
        case .codexSecondary: UsageColorScheme.classicCodexSecondaryColor(0)
        case .codexExtraUsage: UsageColorScheme.classicCodexExtraUsageColor
        case .geminiFiveHour: UsageColorScheme.classicGeminiFiveHourColor(0)
        case .geminiWeekly: UsageColorScheme.classicGeminiWeeklyColor(0)
        case .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly: UsageColorScheme.classicAntigravityThirdPartyColor(0)
        }
    }
}

extension UsageColorScheme {
    /// The base color a limit uses under its provider's palette, or nil for classic (which has hand-picked tiers)
    static func paletteBaseHex(_ type: LimitType, preferences: ProviderPreferences) -> String? {
        switch preferences.palette {
        case .classic: nil
        case .brand: type.brandHex
        case .custom: preferences.customColors[type.rawValue] ?? type.brandHex
        }
    }

    /// A limit's color at this usage under its provider's brand or custom palette; nil means use the classic colors
    static func paletteColor(_ type: LimitType, percentage: Double) -> NSColor? {
        guard let hex = paletteBaseHex(type, preferences: UserSettings.shared.preferences(for: type.provider)),
              let base = LimitColorMath.rgb(fromHex: hex) else { return nil }
        return NSColor(LimitColorMath.shade(base, tier: .init(percentage: percentage)))
    }

    static func paletteColorSwiftUI(_ type: LimitType, percentage: Double, opacity: Double) -> Color? {
        paletteColor(type, percentage: percentage).map { Color(nsColor: $0).opacity(opacity) }
    }

    /// The color a limit shows at low usage right now, whatever the palette
    static func currentBaseColor(_ type: LimitType) -> NSColor {
        paletteColor(type, percentage: 0) ?? type.classicColor
    }
}

extension NSColor {
    convenience init(_ rgb: LimitColorMath.RGB) {
        self.init(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    /// sRGB components, for hex conversion
    var limitRGB: LimitColorMath.RGB? {
        guard let srgb = usingColorSpace(.sRGB) else { return nil }
        return .init(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent)
    }
}
