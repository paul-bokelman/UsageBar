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
        case .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly: UsageColorScheme.antigravityThirdPartyColor(percentage, weekly: self == .antigravityThirdPartyWeekly)
        }
        return Color(nsColor: nsColor)
    }
}

/// The limit's menu bar shape, filled to the current usage
struct LimitGlyph: View {
    let type: LimitType
    let percentage: Double?
    var size: CGFloat = 18
    /// Colors come from the provider's palette, which isn't an input; observing redraws on a palette or color change
    @ObservedObject private var settings = UserSettings.shared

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
    /// Draw only this provider's group, as its own settings thumbnails do
    var provider: ProviderType?
    weak var button: NSStatusBarButton?
    /// The renderer reads preferences (colors, layout, used/remaining) itself; observing redraws when they change
    @ObservedObject private var settings = UserSettings.shared

    var body: some View {
        let renderer = MenuBarIconRenderer()
        renderer.overrides = overrides
        let claude = provider == nil || provider == .claude ? data.usageData : nil
        let codex = provider == nil || provider == .codex ? data.codexUsageData : nil
        let gemini = provider == nil || provider == .gemini ? data.geminiUsageData : nil
        let image = renderer.createIcon(usageData: claude, codexUsageData: codex, geminiUsageData: gemini, button: button)
        return Image(nsImage: image)
            .foregroundStyle(UsageColorScheme.isDarkMode(for: button) ? .white : .black)
    }
}

/// One provider's real menu bar icon with an option swapped, on a menu-bar-tinted tile for thumbnail pickers
struct MenuBarIconThumbnail: View {
    @ObservedObject var data: DataRefreshManager
    let provider: ProviderType
    var overrides: MenuBarIconRenderer.Overrides
    weak var button: NSStatusBarButton?

    var body: some View {
        var overrides = overrides
        overrides.size = overrides.size ?? .large
        return MenuBarIconImage(data: data, overrides: overrides, provider: provider, button: button)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(backdrop)
            .clipShape(.rect(cornerRadius: 8))
    }

    /// Thumbnails sit on the same tint as the preview's menu bar so colors read the same
    private var backdrop: Color {
        UsageColorScheme.isDarkMode(for: button)
            ? Color(red: 0.16, green: 0.16, blue: 0.30)
            : Color(red: 0.78, green: 0.80, blue: 1.0)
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
    /// The provider's 5-hour and weekly colors
    var primary: Color = .green
    var secondary: Color = .purple

    var body: some View {
        switch type {
        case .ring:
            ZStack {
                Circle().trim(from: 0, to: 0.62)
                    .stroke(primary, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: 26, height: 26)
                Circle().trim(from: 0, to: 0.38)
                    .stroke(secondary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [3, 2]))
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
                let dots: [(CGFloat, CGFloat, Color)] = [(0.35, 0.55, primary), (0.7, 0.45, secondary)]
                for (x, y, color) in dots {
                    let point = CGPoint(x: inset.minX + inset.width * x, y: inset.maxY - inset.height * y)
                    context.fill(Path(ellipseIn: CGRect(x: point.x - 3.5, y: point.y - 3.5, width: 7, height: 7)), with: .color(color))
                }
            }
        }
    }
}

// MARK: - Limit Colors

/// A limit's color dot. Clicking it opens a small editor: the system color picker, a hex field, and reset.
/// `hex` is the custom base color; nil means the limit uses its brand color.
struct LimitColorSwatch: View {
    let type: LimitType
    let title: String
    @Binding var hex: String?
    @State private var editing = false

    var body: some View {
        Button { editing = true } label: {
            Circle()
                .fill(Color(nsColor: NSColor(LimitColorEditor.base(type: type, hex: hex))))
                .frame(width: 16, height: 16)
                .overlay { Circle().strokeBorder(.primary.opacity(0.25), lineWidth: 0.5) }
                .padding(3)
                .overlay {
                    Circle().strokeBorder(editing ? Color.accentColor : .clear, lineWidth: 2)
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Change the \(title) color")
        .accessibilityLabel("\(title) color")
        .accessibilityValue(LimitColorEditor.hexString(type: type, hex: hex))
        .popover(isPresented: $editing, arrowEdge: .bottom) {
            LimitColorEditor(type: type, title: title, hex: $hex)
        }
    }
}

/// Popover content for one limit's color
struct LimitColorEditor: View {
    let type: LimitType
    let title: String
    @Binding var hex: String?
    @State private var draft = ""
    @FocusState private var hexFocused: Bool

    static func base(type: LimitType, hex: String?) -> LimitColorMath.RGB {
        hex.flatMap(LimitColorMath.rgb(fromHex:)) ?? LimitColorMath.rgb(fromHex: type.brandHex)!
    }

    static func hexString(type: LimitType, hex: String?) -> String {
        LimitColorMath.hex(from: base(type: type, hex: hex))
    }

    private var base: LimitColorMath.RGB { Self.base(type: type, hex: hex) }
    private var draftIsValid: Bool { LimitColorMath.rgb(fromHex: draft) != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)

            HStack(spacing: 10) {
                ColorPicker("Color", selection: pickerColor, supportsOpacity: false)
                    .labelsHidden()
                TextField("Hex", text: $draft, prompt: Text("#RRGGBB"))
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .frame(width: 96)
                    .focused($hexFocused)
                    .onSubmit(commitDraft)
                    .onChange(of: draft) { _ in
                        // Apply as soon as it's a full color, so the swatch and menu bar follow along
                        let cleaned = draft.trimmingCharacters(in: .whitespaces)
                        if cleaned.filter(\.isHexDigit).count == 6, draftIsValid { commitDraft() }
                    }
                    .overlay(alignment: .trailing) {
                        if !draftIsValid && !draft.isEmpty {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.orange)
                                .padding(.trailing, 6)
                                .help("Use six hex digits, like #D97757")
                        }
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 14) {
                    tier(.normal, "Under 70%")
                    tier(.warning, "70%+")
                    tier(.critical, "90%+")
                }
                Text("Rings deepen as the limit runs low.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack {
                Text(hex == nil ? "Brand color" : "Custom")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset to Brand") {
                    hex = nil
                    draft = type.brandHex
                }
                .disabled(hex == nil)
            }
        }
        .padding(14)
        .frame(width: 260)
        .onAppear { draft = Self.hexString(type: type, hex: hex) }
    }

    private func tier(_ tier: LimitColorMath.Tier, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color(nsColor: NSColor(LimitColorMath.shade(base, tier: tier))))
                .frame(width: 10, height: 10)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var pickerColor: Binding<Color> {
        Binding(
            get: { Color(nsColor: NSColor(base)) },
            set: { color in
                guard let rgb = NSColor(color).limitRGB else { return }
                let newHex = LimitColorMath.hex(from: rgb)
                apply(newHex)
                if !hexFocused { draft = newHex }
            }
        )
    }

    private func commitDraft() {
        guard let rgb = LimitColorMath.rgb(fromHex: draft) else { return }
        apply(LimitColorMath.hex(from: rgb))
    }

    /// Picking the brand color again counts as back to brand, so "Reset" isn't left on for nothing
    private func apply(_ newHex: String) {
        let value: String? = newHex == type.brandHex ? nil : newHex
        if value != hex { hex = value }
    }
}
