//
//  MenuBarIconRenderer.swift
//  UsageBar
//
//  Created by Claude Code on 2025-12-02.
//

import SwiftUI
import AppKit

/// 菜单栏图标渲染器
/// 负责所有图标的绘制逻辑，支持彩色和单色两种模式
/// 从 MenuBarUI 中提取以实现职责分离
class MenuBarIconRenderer {
    
    // MARK: - Settings Reference
    
    /// 用户设置实例
    private let settings: UserSettings
    /// 菜单栏指标图标尺寸，由用户在「通用 → 显示设置」选择的档位决定。
    /// 圆环、矩形、菱形、六边形以及无数据占位都必须走这里，否则切换状态或形状时图标会跳变
    private var metricIconSize: CGFloat { menuBarIconSize.pointSize }

    /// Settings previews render the icon as it would look with another option picked.
    /// Overrides apply to every provider drawn, so previews pass a single provider's data
    struct Overrides {
        var style: IconStyleMode?
        var content: IconDisplayMode?
        var size: MenuBarIconSize?
        var showsPercentage: Bool?
        var ringLayout: RingLayout?
    }
    var overrides = Overrides()
    private var menuBarIconSize: MenuBarIconSize { overrides.size ?? settings.menuBarIconSize }

    /// A provider's saved look with any preview overrides applied
    private func look(for provider: ProviderType) -> ProviderPreferences {
        var look = settings.preferences(for: provider)
        if let style = overrides.style { look.style = style }
        if let content = overrides.content { look.content = content }
        if let shows = overrides.showsPercentage { look.showsPercentage = shows }
        if let layout = overrides.ringLayout { look.ringLayout = layout }
        return look
    }

    /// What every metric icon of one provider group needs to know about its look
    private struct MetricLook {
        let isMonochrome: Bool
        /// Color styles: translucent draws no backing disc; tinted does
        let removeBackground: Bool
        let showsNumber: Bool
    }

    /// 菜单栏品牌图标（Claude / Codex logo）尺寸。
    /// 按 16/18 的原始比例跟随指标图标缩放：实心 logo 的视觉重量比空心圆环大，
    /// 略小才平衡；写死成 16 会让它随着指标图标放大而相对越缩越小
    private var providerBrandIconSize: CGFloat { metricIconSize * (16.0 / 18.0) }

    /// 口径切换动画正在进行的那一帧。
    /// 仅由 `MenuBarUI` 在逐帧重画期间写入，画完立刻清空；为 nil 时走静态口径。
    var transition: RemainingModeTransition?

    /// 口径切换动画的一帧：从哪个口径切向哪个、缓动后的进度
    struct RemainingModeTransition {
        /// Used/remaining is per provider; only this provider's icons animate
        let provider: ProviderType
        let from: Bool
        let to: Bool
        /// 已经过 spring 缓动的进度，可能略微超过 1（过冲）
        let progress: Double
    }

    /// 算出某个指标这一帧该画成什么样。
    ///
    /// The no-data placeholder (an empty 0% shell) never flips to remaining or animates:
    /// flipped, "no data" would read as "100% left".
    /// Used/remaining comes from the provider's preferences, shared with its popover column: clicking
    /// the column posts `.remainingModeToggled`, and MenuBarManager animates the icon across.
    private func displayState(usedPercentage: Double, provider: ProviderType, isPlaceholder: Bool = false) -> UsageDisplayMode.State {
        guard !isPlaceholder else {
            return UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: false)
        }
        guard let transition, transition.provider == provider else {
            return UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: settings.preferences(for: provider).showsRemaining)
        }
        return UsageDisplayMode.interpolate(
            from: UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: transition.from),
            to: UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: transition.to),
            progress: transition.progress
        )
    }
    
    // MARK: - Initialization
    
    init(settings: UserSettings = .shared) {
        self.settings = settings
    }
    
    // MARK: - Public API

    /// The menu bar icon: one group per provider with data (Claude, Codex, Gemini), each drawn in its own look
    func createIcon(
        usageData: UsageData?,
        codexUsageData: CodexUsageData? = nil,
        geminiUsageData: GeminiUsageData? = nil,
        button: NSStatusBarButton?
    ) -> NSImage {
        guard usageData != nil || codexUsageData != nil || geminiUsageData != nil else {
            return createPlaceholderIcon(button: button)
        }

        let allTypes = settings.getActiveDisplayTypes(usageData: usageData, codexUsageData: codexUsageData, geminiUsageData: geminiUsageData, forMenuBar: true)
        var groups: [ProviderGroup] = []
        for provider in ProviderType.allCases {
            switch provider {
            case .claude: guard usageData != nil else { continue }
            case .codex: guard codexUsageData != nil else { continue }
            case .gemini: guard geminiUsageData != nil else { continue }
            }
            let look = look(for: provider)
            let canUseColor = settings.canUseColoredTheme(for: provider, usageData: usageData, codexUsageData: codexUsageData, geminiUsageData: geminiUsageData)
            let metricLook = MetricLook(
                isMonochrome: look.style == .monochrome || !canUseColor,
                removeBackground: look.style == .colorTranslucent,
                showsNumber: look.showsPercentage
            )
            let types = allTypes.filter { $0.provider == provider }
            let metrics = buildMetricIcons(
                types: types, layout: look.ringLayout, look: metricLook,
                claude: usageData, codex: codexUsageData, gemini: geminiUsageData, button: button
            )
            groups.append(ProviderGroup(provider: provider, content: look.content, isMonochrome: metricLook.isMonochrome, metrics: metrics))
        }
        return createProviderGroupsIcon(groups: groups, button: button)
    }

    /// No data yet: an empty 0% ring (never flipped to "100 left", which would misread as available)
    private func createPlaceholderIcon(button: NSStatusBarButton?) -> NSImage {
        let look = look(for: settings.activeProviders.first ?? .claude)
        let isMonochrome = look.style == .monochrome
        if look.content == .none {
            return createMenuBarDividerIcon(isMonochrome: isMonochrome)
        }
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        let placeholder = displayState(usedPercentage: 0, provider: .claude, isPlaceholder: true)
        return isMonochrome
            ? createCircleTemplateImage(state: placeholder, size: size, showsNumber: look.showsPercentage)
            : createCircleImage(state: placeholder, size: size, showsNumber: look.showsPercentage, button: button, removeBackground: true)
    }

    // MARK: - Provider Groups

    private struct ProviderGroup {
        let provider: ProviderType
        let content: IconDisplayMode
        let isMonochrome: Bool
        let metrics: [NSImage]
    }

    /// Lays the groups out left to right: [logo] + [metrics] per provider, as each provider's Show setting says.
    /// A divider separates groups unless the next one starts with its logo, which already marks the boundary.
    private func createProviderGroupsIcon(groups: [ProviderGroup], button: NSStatusBarButton?) -> NSImage {
        let shown = groups.filter { $0.content != .none }
        let allMonochrome = shown.allSatisfy(\.isMonochrome)
        guard !shown.isEmpty else {
            return createMenuBarDividerIcon(isMonochrome: groups.allSatisfy(\.isMonochrome))
        }

        var parts: [NSImage] = []
        var groupsDrawn = 0
        for group in shown {
            var groupParts: [NSImage] = []
            let brand = createProviderBrandIcon(group.provider, isMonochrome: group.isMonochrome, size: providerBrandIconSize)
            switch group.content {
            case .none:
                continue
            case .iconOnly:
                groupParts = [brand]
            case .both:
                // A logo with nothing after it would read as "this provider is fine"; skip the group instead
                if !group.metrics.isEmpty { groupParts = [brand] + group.metrics }
            case .percentageOnly:
                groupParts = group.metrics
            }
            guard !groupParts.isEmpty else { continue }

            // Mixed looks: a template image would be tinted whole, so monochrome parts get the menu bar color baked in
            if group.isMonochrome && !allMonochrome {
                let foreground = UsageColorScheme.menuBarIconTextColor(for: button)
                groupParts = groupParts.map { tinted($0, with: foreground) }
            }
            if !parts.isEmpty && group.content == .percentageOnly {
                parts.append(createMenuBarDividerIcon(isMonochrome: allMonochrome))
            }
            parts += groupParts
            groupsDrawn += 1
        }

        if parts.isEmpty { return createSimpleCircleIcon() }
        let combined = parts.count == 1 ? parts[0] : combineIcons(parts, spacing: groupsDrawn == 1 ? 3.0 : 2.0, height: metricIconSize)
        combined.isTemplate = allMonochrome
        return combined
    }

    /// A copy of `image` with every visible pixel painted `color`, keeping its alpha
    private func tinted(_ image: NSImage, with color: NSColor) -> NSImage {
        let result = NSImage(size: image.size)
        result.lockFocus()
        let rect = NSRect(origin: .zero, size: image.size)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
        color.set()
        rect.fill(using: .sourceIn)
        result.unlockFocus()
        return result
    }

    // MARK: - Metric Icons

    /// One provider's metric icons in display order. With a merged ring layout, each
    /// 5-hour/weekly pair that both show becomes one icon in the position of the first.
    private func buildMetricIcons(
        types: [LimitType], layout: RingLayout, look: MetricLook,
        claude: UsageData?, codex: CodexUsageData?, gemini: GeminiUsageData?, button: NSStatusBarButton?
    ) -> [NSImage] {
        // Only limits with a number to draw can pair up; Claude lists its two windows even before they report
        let drawable = types.filter { type in
            type == .codexExtraUsage || Self.percentage(of: type, claude: claude, codex: codex, gemini: gemini) != nil
        }
        let slots: [RingPairing.Slot<LimitType>] = layout.isMerged
            ? RingPairing.slots(drawable, pairs: UserSettings.ringPairs)
            : drawable.map { .single($0) }

        return slots.compactMap { slot -> NSImage? in
            switch slot {
            case .single(.codexExtraUsage):
                // Credits are a prepaid wallet with no limit, so the badge shows the balance, not a percentage
                guard let extra = codex?.extraUsage, extra.enabled, let text = Self.codexExtraUsageBadgeText(extra) else { return nil }
                return createCodexExtraUsageIcon(text: text, isExhausted: extra.isExhausted, look: look, button: button)
            case .single(let type):
                guard let percentage = Self.percentage(of: type, claude: claude, codex: codex, gemini: gemini) else { return nil }
                return createMetricIcon(type, percentage: percentage, look: look, button: button)
            case .pair(let outer, let inner):
                guard let outerPercentage = Self.percentage(of: outer, claude: claude, codex: codex, gemini: gemini),
                      let innerPercentage = Self.percentage(of: inner, claude: claude, codex: codex, gemini: gemini) else { return nil }
                return createRingPairImage(
                    outer: (outer, displayState(usedPercentage: outerPercentage, provider: outer.provider)),
                    inner: (inner, displayState(usedPercentage: innerPercentage, provider: inner.provider)),
                    layout: layout, look: look, button: button
                )
            }
        }
    }

    /// Used percentage of a limit, or nil when its provider hasn't reported it
    private static func percentage(of type: LimitType, claude: UsageData?, codex: CodexUsageData?, gemini: GeminiUsageData?) -> Double? {
        switch type {
        case .fiveHour: claude?.fiveHour?.percentage
        case .sevenDay: claude?.sevenDay?.percentage
        case .opusWeekly: claude?.opus?.percentage
        case .sonnetWeekly: claude?.sonnet?.percentage
        case .extraUsage: claude?.extraUsage.flatMap { $0.enabled ? $0.percentage : nil }
        case .codexPrimary: codex?.primary?.percentage
        case .codexSecondary: codex?.secondary?.percentage
        case .codexExtraUsage: nil
        case .geminiFiveHour: gemini?.fiveHour?.percentage
        case .geminiWeekly: gemini?.weekly?.percentage
        case .antigravityThirdPartyFiveHour: gemini?.thirdPartyFiveHour?.percentage
        case .antigravityThirdPartyWeekly: gemini?.thirdPartyWeekly?.percentage
        }
    }

    /// Arc color of a round limit, picked by how much of it is used
    private static func ringColor(_ type: LimitType, percentage: Double, button: NSStatusBarButton?) -> NSColor {
        switch type {
        case .sevenDay: UsageColorScheme.sevenDayColorAdaptive(percentage, for: button)
        case .codexPrimary: UsageColorScheme.codexPrimaryColorAdaptive(percentage, for: button)
        case .codexSecondary: UsageColorScheme.codexSecondaryColorAdaptive(percentage, for: button)
        case .geminiFiveHour: UsageColorScheme.geminiFiveHourColorAdaptive(percentage, for: button)
        case .geminiWeekly: UsageColorScheme.geminiWeeklyColorAdaptive(percentage, for: button)
        case .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly: UsageColorScheme.antigravityThirdPartyColorAdaptive(percentage, weekly: type == .antigravityThirdPartyWeekly, for: button)
        default: UsageColorScheme.fiveHourColorAdaptive(percentage, for: button)
        }
    }

    /// A single metric: a ring for the time windows, a square/diamond for Opus/Sonnet, a hexagon for Extra Usage
    private func createMetricIcon(_ type: LimitType, percentage: Double, look: MetricLook, button: NSStatusBarButton?) -> NSImage? {
        let state = displayState(usedPercentage: percentage, provider: type.provider)
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        switch type {
        case .opusWeekly:
            return ShapeIconRenderer.createVerticalRectangleIcon(state: state, canvasSize: metricIconSize, isMonochrome: look.isMonochrome, showsNumber: look.showsNumber, button: button, removeBackground: look.removeBackground)
        case .sonnetWeekly:
            return ShapeIconRenderer.createHorizontalRectangleIcon(state: state, canvasSize: metricIconSize, isMonochrome: look.isMonochrome, showsNumber: look.showsNumber, button: button, removeBackground: look.removeBackground)
        case .extraUsage:
            return ShapeIconRenderer.createHexagonIcon(state: state, canvasSize: metricIconSize, isMonochrome: look.isMonochrome, showsNumber: look.showsNumber, button: button, removeBackground: look.removeBackground)
        case .codexExtraUsage:
            return nil
        default:
            if look.isMonochrome {
                return createCircleTemplateImage(state: state, size: size, useSevenDayStyle: type.usesDashedStyle, showsNumber: look.showsNumber)
            }
            return createCircleImage(
                state: state, size: size,
                colorOverride: Self.ringColor(type, percentage: percentage, button: button),
                useDashedStyle: type.usesDashedStyle, showsNumber: look.showsNumber,
                button: button, removeBackground: look.removeBackground
            )
        }
    }

    private func createProviderBrandIcon(_ provider: ProviderType, isMonochrome: Bool, size: CGFloat) -> NSImage {
        ImageHelper.providerMark(provider, size: size, template: isMonochrome)
    }

    // MARK: - Merged Rings

    /// Both of a provider's time windows in one icon, without numbers.
    /// The 5-hour window always takes the outer ring: it moves fastest, so it gets the longest arc.
    /// - `.concentric`: the weekly window is a second, smaller ring inside
    /// - `.ringAndPie`: the weekly window fills the middle like a pie chart
    private func createRingPairImage(
        outer: (type: LimitType, state: UsageDisplayMode.State),
        inner: (type: LimitType, state: UsageDisplayMode.State),
        layout: RingLayout, look: MetricLook, button: NSStatusBarButton?
    ) -> NSImage {
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        let image = NSImage(size: size)
        image.lockFocus()

        let center = NSPoint(x: size.width / 2, y: size.height / 2)
        // Same outer radius and stroke as a single ring, so a merged icon lines up with its neighbours
        let radius = min(size.width, size.height) / 2 - 2
        let lineWidth: CGFloat = 2.5
        let trackColor = look.isMonochrome ? NSColor.labelColor.withAlphaComponent(0.25) : NSColor.gray.withAlphaComponent(0.5)
        let colorOf = { (metric: (type: LimitType, state: UsageDisplayMode.State)) -> NSColor in
            look.isMonochrome ? .labelColor : Self.ringColor(metric.type, percentage: metric.state.usedPercentage, button: button)
        }

        if !look.isMonochrome && !look.removeBackground {
            UsageColorScheme.menuBarIconBackgroundColor(for: button).setFill()
            NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)).fill()
        }

        strokeTrack(center: center, radius: radius, dashed: outer.type.usesDashedStyle, color: trackColor)
        strokeProgressArc(center: center, radius: radius, state: outer.state, lineWidth: lineWidth, color: colorOf(outer))

        switch layout {
        case .concentric:
            let innerLineWidth: CGFloat = 2.2
            let gap: CGFloat = 1.2
            let innerRadius = radius - lineWidth / 2 - gap - innerLineWidth / 2
            strokeTrack(center: center, radius: innerRadius, dashed: inner.type.usesDashedStyle, color: trackColor, dash: [2, 1])
            strokeProgressArc(center: center, radius: innerRadius, state: inner.state, lineWidth: innerLineWidth, color: colorOf(inner))

        case .ringAndPie, .separate:
            let gap: CGFloat = 1.3
            let pieRadius = radius - lineWidth / 2 - gap
            let disc = NSBezierPath(ovalIn: NSRect(x: center.x - pieRadius, y: center.y - pieRadius, width: pieRadius * 2, height: pieRadius * 2))
            (look.isMonochrome ? NSColor.labelColor.withAlphaComponent(0.2) : NSColor.gray.withAlphaComponent(0.3)).setFill()
            disc.fill()

            let fill = inner.state.fill
            if fill.length >= 0.999 {
                colorOf(inner).setFill()
                disc.fill()
            } else if fill.length > 0.005 {
                let wedge = NSBezierPath()
                wedge.move(to: center)
                // 12 o'clock is 90°, filling clockwise like the rings
                wedge.appendArc(withCenter: center, radius: pieRadius, startAngle: 90 - CGFloat(fill.from) * 360, endAngle: 90 - CGFloat(fill.to) * 360, clockwise: true)
                wedge.close()
                colorOf(inner).setFill()
                wedge.fill()
            }
        }

        image.unlockFocus()
        image.isTemplate = look.isMonochrome
        return image
    }

    // MARK: - Ring Primitives

    private func strokeTrack(center: NSPoint, radius: CGFloat, dashed: Bool, color: NSColor, dash: [CGFloat] = [3, 1]) {
        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360, clockwise: false)
        path.lineWidth = 1.5
        if dashed {
            path.setLineDash(dash, count: dash.count, phase: 0)
        }
        color.setStroke()
        path.stroke()
    }

    /// The progress arc, from 12 o'clock clockwise (or from the end of the used arc in remaining mode).
    /// Round caps poke past both ends of the arc, so below 50% the arc is trimmed by up to one cap's
    /// worth to keep small values honest; at 100% the caps go flat so the ring closes cleanly.
    private func strokeProgressArc(center: NSPoint, radius: CGFloat, state: UsageDisplayMode.State, lineWidth: CGFloat, color: NSColor) {
        let displayedPercentage = state.displayedPercentage
        let fill = state.fill
        let baseAngle = CGFloat(fill.length) * 360
        let anchorAngle = 90 - CGFloat(fill.from) * 360
        let capAngle = (lineWidth / (2 * CGFloat.pi * radius)) * 360

        let progressAngle: CGFloat
        let startAngle: CGFloat
        if displayedPercentage >= 100 {
            progressAngle = baseAngle
            startAngle = anchorAngle
        } else {
            progressAngle = baseAngle - capAngle * min(1.0, CGFloat(displayedPercentage / 50.0))
            startAngle = anchorAngle - capAngle / 2 + 0.5
        }

        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: startAngle - progressAngle, clockwise: true)
        path.lineWidth = lineWidth
        path.lineCapStyle = displayedPercentage >= 100 ? .butt : .round
        color.setStroke()
        path.stroke()
    }

    // MARK: - Icon Drawing - Colored Mode (彩色模式)

    private func createCircleImage(state: UsageDisplayMode.State, size: NSSize, colorOverride: NSColor? = nil, useDashedStyle: Bool = false, showsNumber: Bool = true, button: NSStatusBarButton?, removeBackground: Bool = false) -> NSImage {
        // 配色按已用量、弧长与数字按显示口径，见 UsageDisplayMode.State
        let image = NSImage(size: size)
        image.lockFocus()

        let center = NSPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 - 2

        if !removeBackground {
            let backgroundCircle = NSBezierPath()
            backgroundCircle.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360, clockwise: false)
            UsageColorScheme.menuBarIconBackgroundColor(for: button).setFill()
            backgroundCircle.fill()
        }

        // 7天/Codex secondary 限制使用虚线以区分实线圆
        strokeTrack(center: center, radius: radius, dashed: useDashedStyle, color: NSColor.gray.withAlphaComponent(0.5))

        // 配色始终按已用量算：余量模式下 90% 已用仍是红色，警示语义不被口径切换反转
        let color = colorOverride ?? UsageColorScheme.fiveHourColorAdaptive(state.usedPercentage, for: button)
        strokeProgressArc(center: center, radius: radius, state: state, lineWidth: 2.5, color: color)

        if showsNumber {
            drawCenteredNumber(state.displayedPercentage, center: center, size: size, color: UsageColorScheme.menuBarIconTextColor(for: button))
        }

        image.unlockFocus()
        return image
    }

    // MARK: - Icon Drawing - Template Mode (单色模式)

    private func createCircleTemplateImage(state: UsageDisplayMode.State, size: NSSize, useSevenDayStyle: Bool = false, showsNumber: Bool = true) -> NSImage {
        // 单色模板由系统按菜单栏前景色统一上色，不看已用量，只取显示口径
        let image = NSImage(size: size)
        image.lockFocus()

        let center = NSPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 - 2

        // 7天限制使用虚线以区分5小时限制
        strokeTrack(center: center, radius: radius, dashed: useSevenDayStyle, color: NSColor.labelColor.withAlphaComponent(0.25))
        strokeProgressArc(center: center, radius: radius, state: state, lineWidth: 2.5, color: .labelColor)

        if showsNumber {
            drawCenteredNumber(state.displayedPercentage, center: center, size: size, color: .black)
        }

        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    /// The percentage in the middle of a ring; three digits get a smaller, bolder face to fit
    private func drawCenteredNumber(_ displayedPercentage: Double, center: NSPoint, size: NSSize, color: NSColor) {
        let fontSize: CGFloat = displayedPercentage >= 100 ? size.width * 0.275 : size.width * 0.4
        let font = NSFont.systemFont(ofSize: fontSize, weight: displayedPercentage >= 100 ? .bold : .semibold)
        let text = "\(Int(displayedPercentage))"
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraphStyle]
        let textSize = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: center.x - textSize.width / 2, y: center.y - textSize.height / 2), withAttributes: attrs)
    }

    // MARK: - Utility Icons

    /// 创建简单圆形图标（备用）
    private func createSimpleCircleIcon() -> NSImage {
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        let image = NSImage(size: size)
        image.lockFocus()

        let rect = NSRect(x: 3, y: 3, width: 12, height: 12)
        let path = NSBezierPath(ovalIn: rect)

        NSColor.labelColor.setStroke()
        path.lineWidth = 2.0
        path.stroke()

        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    // MARK: - Icon Combination Methods (v2.0)

    /// 组合多个图标到单个图像
    /// - Parameters:
    ///   - icons: 要组合的图标数组
    ///   - spacing: 图标间距
    ///   - height: 统一高度（默认18）
    /// - Returns: 组合后的图标
    private func combineIcons(_ icons: [NSImage], spacing: CGFloat = 3.0, height: CGFloat = 18) -> NSImage {
        guard !icons.isEmpty else {
            return createSimpleCircleIcon()
        }

        // 计算总宽度
        let totalWidth = icons.reduce(0) { $0 + $1.size.width } + CGFloat(icons.count - 1) * spacing
        let size = NSSize(width: totalWidth, height: height)

        let image = NSImage(size: size)
        image.lockFocus()

        var currentX: CGFloat = 0
        for icon in icons {
            let y = (height - icon.size.height) / 2  // 垂直居中
            icon.draw(at: NSPoint(x: currentX, y: y),
                     from: NSRect(origin: .zero, size: icon.size),
                     operation: .sourceOver,
                     fraction: 1.0)
            currentX += icon.size.width + spacing
        }

        image.unlockFocus()
        return image
    }

    /// Codex 额外用量徽章（六边形 + 余额点数）。
    ///
    /// 和另外两个 Codex 指标不同，它不画进度弧——credits 是没有限额的预付钱包，画不出
    /// 诚实的比例，详见 `CodexExtraUsageData.percentage` 的注释。
    private func createCodexExtraUsageIcon(
        text: String,
        isExhausted: Bool,
        look: MetricLook,
        button: NSStatusBarButton?
    ) -> NSImage? {
        ShapeIconRenderer.createHexagonBadgeIcon(
            text: text,
            canvasSize: metricIconSize,
            isMonochrome: look.isMonochrome,
            color: UsageColorScheme.codexExtraUsageBadgeColorAdaptive(isExhausted: isExhausted, for: button),
            button: button,
            removeBackground: look.removeBackground
        )
    }

    /// 徽章里显示的文本：无限额度用 ∞，其余显示余额点数（大数缩写成 2.5k）
    static func codexExtraUsageBadgeText(_ extra: CodexExtraUsageData) -> String? {
        if extra.unlimited { return "∞" }
        return extra.menuBarBalanceText
    }

    /// 创建轻量分隔线图标（用于"不显示图标"模式）
    private func createMenuBarDividerIcon(isMonochrome: Bool) -> NSImage {
        let width: CGFloat = 5
        let height: CGFloat = metricIconSize
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()

        let lineRect = NSRect(x: (width - 1) / 2, y: 1, width: 1, height: height - 2)
        let linePath = NSBezierPath(rect: lineRect)
        let lineColor = isMonochrome ? NSColor.labelColor : NSColor.secondaryLabelColor
        let gradient = NSGradient(colors: [
            lineColor.withAlphaComponent(0.0),
            lineColor.withAlphaComponent(0.55),
            lineColor.withAlphaComponent(0.55),
            lineColor.withAlphaComponent(0.0)
        ])
        gradient?.draw(in: linePath, angle: 90)

        image.unlockFocus()
        if isMonochrome { image.isTemplate = true }
        return image
    }

}
