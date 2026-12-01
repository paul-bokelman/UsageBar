//
//  SettingsComponents.swift
//  UsageBar
//
//  Building blocks shared by the settings panes: pane identity, brand icons, live limit glyphs,
//  thumbnail option pickers and the menu bar preview.
//

import SwiftUI

// MARK: - Panes

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, claude, codex, gemini, about

    var id: Self { self }

    init(provider: ProviderType) {
        switch provider {
        case .claude: self = .claude
        case .codex: self = .codex
        case .gemini: self = .gemini
        }
    }

    var provider: ProviderType? {
        switch self {
        case .general, .about: nil
        case .claude: .claude
        case .codex: .codex
        case .gemini: .gemini
        }
    }

    var title: String {
        switch self {
        case .general: "General"
        case .about: "About"
        default: provider?.displayName ?? ""
        }
    }

    /// Toolbar tab image. The toolbar scales images to fill its 32pt slot, so each badge is drawn
    /// at 24pt inside a transparent 32pt canvas; all tabs then sit at the same size with even
    /// padding inside the selection highlight.
    var image: NSImage {
        let canvas: CGFloat = 32, badge: CGFloat = 24
        let pane = self
        return NSImage(size: NSSize(width: canvas, height: canvas), flipped: false) { rect in
            let frame = rect.insetBy(dx: (canvas - badge) / 2, dy: (canvas - badge) / 2)
            if let provider = pane.provider {
                ImageHelper.providerMark(provider, size: badge).draw(in: frame)
            } else if pane == .about {
                // The app icon's artwork fills about 80% of its canvas; scale it up to match the badges
                NSApp.applicationIconImage.draw(in: frame.insetBy(dx: -badge * 0.11, dy: -badge * 0.11))
            } else {
                let shape = NSBezierPath(roundedRect: frame, xRadius: badge * 0.225, yRadius: badge * 0.225)
                NSGradient(starting: NSColor(white: 0.62, alpha: 1), ending: NSColor(white: 0.42, alpha: 1))?.draw(in: shape, angle: -90)
                let config = NSImage.SymbolConfiguration(pointSize: badge * 0.58, weight: .medium)
                    .applying(.init(paletteColors: [.white]))
                if let gear = NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
                    gear.draw(at: NSPoint(x: frame.midX - gear.size.width / 2, y: frame.midY - gear.size.height / 2),
                              from: .zero, operation: .sourceOver, fraction: 1)
                }
            }
            return true
        }
    }

    /// UserDefaults key of the last pane viewed; the window reopens on it
    static let storageKey = "settingsPane"
}

// MARK: - Icons

/// Provider brand mark on its rounded square, from toolbar size up to the pane header
struct ProviderLogo: View {
    let provider: ProviderType
    var size: CGFloat

    var body: some View {
        Image(nsImage: ImageHelper.providerMark(provider, size: size))
            .resizable()
            .frame(width: size, height: size)
    }
}

// MARK: - Limit Glyph

extension LimitType {
    /// Name inside its provider's pane, where "Gemini" and "Limit" go without saying
    var shortName: String {
        switch self {
        case .fiveHour, .codexPrimary, .geminiFiveHour: "5-Hour"
        case .sevenDay, .codexSecondary, .geminiWeekly: "Weekly"
        case .opusWeekly: "Opus Weekly"  // only when Claude reports the old per-model fields
        case .sonnetWeekly: "Sonnet Weekly"
        case .extraUsage: "Extra Usage"
        case .codexExtraUsage: "Credits"
        case .antigravityThirdPartyFiveHour: "Claude & GPT 5-Hour"
        case .antigravityThirdPartyWeekly: "Claude & GPT Weekly"
        }
    }

    /// Pane name for a Claude data set: per-model weekly limits use the model Claude names
    /// (e.g. "Fable Weekly"), falling back to the old fixed Opus/Sonnet slots
    func shortName(in usage: UsageData?) -> String {
        switch self {
        case .opusWeekly: usage?.opusModelName.map { "\($0) Weekly" } ?? shortName
        case .sonnetWeekly: usage?.sonnetModelName.map { "\($0) Weekly" } ?? shortName
        default: shortName
        }
    }

    /// The color this limit is drawn in at a given usage, matching the menu bar and popover
    func color(at percentage: Double) -> Color {
        let nsColor: NSColor = switch self {
        case .fiveHour: UsageColorScheme.fiveHourColor(percentage)
        case .sevenDay: UsageColorScheme.sevenDayColor(percentage)
        case .extraUsage: UsageColorScheme.extraUsageColor(percentage)
        case .opusWeekly: UsageColorScheme.opusWeeklyColor(percentage)
        case .sonnetWeekly: UsageColorScheme.sonnetWeeklyColor(percentage)
        case .codexPrimary: UsageColorScheme.codexPrimaryColor(percentage)
        case .codexSecondary: UsageColorScheme.codexSecondaryColor(percentage)
        case .codexExtraUsage: UsageColorScheme.codexExtraUsageBadgeColor(isExhausted: percentage >= 100)
        case .geminiFiveHour: UsageColorScheme.geminiFiveHourColor(percentage)
        case .geminiWeekly: UsageColorScheme.geminiWeeklyColor(percentage)
        case .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly: UsageColorScheme.antigravityThirdPartyColor(percentage)
        }
        return Color(nsColor: nsColor)
    }
}

/// The limit's menu bar shape, filled to the current usage
struct LimitGlyph: View {
    let type: LimitType
    let percentage: Double?
    var size: CGFloat = 18

    var body: some View {
        let used = min(max(percentage ?? 0, 0), 100)
        let color = type.color(at: used)
        Canvas { context, canvasSize in
            let lineWidth = size / 8
            let rect = CGRect(origin: .zero, size: canvasSize).insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            let path = IconShapePaths.pathForLimitType(type, in: rect)
            let dash: [CGFloat] = type.usesDashedStyle ? [lineWidth * 1.2, lineWidth * 0.8] : []
            let track = StrokeStyle(lineWidth: lineWidth, lineCap: .butt, dash: dash)
            context.stroke(path, with: .color(color.opacity(0.22)), style: track)
            if used > 0 {
                let fill = StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: dash)
                context.stroke(path.trimmedPath(from: 0, to: used / 100), with: .color(color), style: fill)
            }
        }
        .frame(width: size, height: size)
        .opacity(percentage == nil ? 0.5 : 1)
        .accessibilityHidden(true)
    }
}

// MARK: - Thumbnail Picker

/// A row of thumbnails with a caption under each, like Appearance in System Settings.
/// The selected thumbnail gets an accent-colored ring.
struct ThumbnailPicker<Option: Hashable, Thumbnail: View>: View {
    @Binding var selection: Option
    let options: [Option]
    let title: (Option) -> String
    @ViewBuilder let thumbnail: (Option) -> Thumbnail

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    VStack(spacing: 6) {
                        thumbnail(option)
                            .frame(width: 68, height: 42)
                            .background(.background.secondary, in: .rect(cornerRadius: 8))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(.separator, lineWidth: 0.5)
                            }
                            .padding(3)
                            .overlay {
                                RoundedRectangle(cornerRadius: 11)
                                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2.5)
                            }
                        Text(title(option))
                            .font(.caption)
                            .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

// MARK: - Menu Bar Preview

/// Renders the real menu bar icon from current data, optionally with one option swapped
struct MenuBarIconImage: View {
    @ObservedObject var data: DataRefreshManager
    var overrides = MenuBarIconRenderer.Overrides()
    /// Thumbnails show a single provider so three of them fit side by side
    var singleProvider = false
    weak var button: NSStatusBarButton?

    var body: some View {
        let renderer = MenuBarIconRenderer()
        renderer.overrides = overrides
        let claude = data.usageData
        let codex = singleProvider && claude != nil ? nil : data.codexUsageData
        let gemini = singleProvider && (claude != nil || codex != nil) ? nil : data.geminiUsageData
        let image = renderer.createIcon(usageData: claude, codexUsageData: codex, geminiUsageData: gemini, button: button)
        return Image(nsImage: image)
            .foregroundStyle(UsageColorScheme.isDarkMode(for: button) ? .white : .black)
    }
}

/// A slice of desktop with the menu bar running across it, showing the icon as it is right now
struct MenuBarPreview: View {
    @ObservedObject var data: DataRefreshManager
    weak var button: NSStatusBarButton?

    var body: some View {
        let dark = UsageColorScheme.isDarkMode(for: button)
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Spacer()
                MenuBarIconImage(data: data, button: button)
                Group {
                    Image(systemName: "wifi")
                    Image(systemName: "battery.75percent")
                    Text(Date.now, format: .dateTime.weekday(.abbreviated).hour().minute())
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(dark ? .white : .black)
            }
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(dark ? Color.black.opacity(0.18) : Color.white.opacity(0.25))
            Spacer(minLength: 0)
        }
        .frame(height: 50)
        .background {
            LinearGradient(
                colors: dark
                    ? [Color(red: 0.10, green: 0.14, blue: 0.30), Color(red: 0.27, green: 0.16, blue: 0.38)]
                    : [Color(red: 0.62, green: 0.77, blue: 1.0), Color(red: 0.86, green: 0.78, blue: 1.0)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        .clipShape(.rect(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Menu bar preview")
    }
}

// MARK: - Popover Graph Thumbnails

/// Miniature of the popover's ring or pace graph
struct GraphThumbnail: View {
    let type: GraphDisplayType

    var body: some View {
        switch type {
        case .ring:
            ZStack {
                Circle().trim(from: 0, to: 0.62)
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: 26, height: 26)
                Circle().trim(from: 0, to: 0.38)
                    .stroke(Color.purple, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [3, 2]))
                    .frame(width: 16, height: 16)
            }
            .rotationEffect(.degrees(-90))
        case .pace:
            Canvas { context, size in
                let inset = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 9)
                var diagonal = Path()
                diagonal.move(to: CGPoint(x: inset.minX, y: inset.maxY))
                diagonal.addLine(to: CGPoint(x: inset.maxX, y: inset.minY))
                context.stroke(diagonal, with: .color(.secondary.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                let dots: [(CGFloat, CGFloat, Color)] = [(0.35, 0.55, .green), (0.7, 0.45, .purple)]
                for (x, y, color) in dots {
                    let point = CGPoint(x: inset.minX + inset.width * x, y: inset.maxY - inset.height * y)
                    context.fill(Path(ellipseIn: CGRect(x: point.x - 3.5, y: point.y - 3.5, width: 7, height: 7)), with: .color(color))
                }
            }
        }
    }
}
