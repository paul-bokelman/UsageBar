//
//  MenuBarIconRenderer.swift
//  UsageBar
//
//  Created by Claude Code on 2025-12-02.
//  Copyright © 2025 f-is-h. All rights reserved.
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
    private var metricIconSize: CGFloat { settings.menuBarIconSize.pointSize }

    /// 菜单栏品牌图标（Claude / Codex logo）尺寸。
    /// 按 16/18 的原始比例跟随指标图标缩放：实心 logo 的视觉重量比空心圆环大，
    /// 略小才平衡；写死成 16 会让它随着指标图标放大而相对越缩越小
    private var providerBrandIconSize: CGFloat { metricIconSize * (16.0 / 18.0) }

    /// 进度显示口径：与 Popover 共用 UserSettings 里的同一份状态。
    /// 用户在主界面点击切换后，settings 的 didSet 会 post `.remainingModeToggled`，
    /// MenuBarManager 借此让菜单栏图标播一段过渡动画翻转过去
    private var showRemainingMode: Bool { settings.showRemainingMode }

    /// 口径切换动画正在进行的那一帧。
    /// 仅由 `MenuBarUI` 在逐帧重画期间写入，画完立刻清空；为 nil 时走静态口径。
    var transition: RemainingModeTransition?

    /// 口径切换动画的一帧：从哪个口径切向哪个、缓动后的进度
    struct RemainingModeTransition {
        let from: Bool
        let to: Bool
        /// 已经过 spring 缓动的进度，可能略微超过 1（过冲）
        let progress: Double
    }

    /// 算出某个指标这一帧该画成什么样。
    ///
    /// 占位图标（自定义模式下无数据时画的 0% 空壳）不参与口径翻转，也不参与动画：
    /// 翻转会把「拿不到数据」显示成「100 可用」，比空壳更容易骗到人。
    private func displayState(usedPercentage: Double, isPlaceholder: Bool = false) -> UsageDisplayMode.State {
        guard !isPlaceholder else {
            return UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: false)
        }
        guard let transition else {
            return UsageDisplayMode.state(usedPercentage: usedPercentage, showRemainingMode: showRemainingMode)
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

    /// 创建菜单栏图标
    /// - Parameters:
    ///   - usageData: Claude 用量数据
    ///   - codexUsageData: Codex 用量数据（nil 表示无 Codex 账号）
    ///   - button: 状态栏按钮（用于获取外观模式）
    /// - Returns: 生成的图标图像
    func createIcon(
        usageData: UsageData?,
        codexUsageData: CodexUsageData? = nil,
        geminiUsageData: GeminiUsageData? = nil,
        button: NSStatusBarButton?
    ) -> NSImage {
        // 确定单色/彩色模式
        let isMonochrome: Bool
        if let data = usageData {
            let canUseColor = settings.canUseColoredTheme(usageData: data)
            let forceMonochrome = !canUseColor && settings.iconStyleMode != .monochrome
            isMonochrome = settings.iconStyleMode == .monochrome || forceMonochrome
        } else {
            isMonochrome = settings.iconStyleMode == .monochrome
        }

        if usageData != nil || codexUsageData != nil || geminiUsageData != nil {
            // One group per provider with data, in display order
            let allTypes = settings.getActiveDisplayTypes(usageData: usageData, codexUsageData: codexUsageData, geminiUsageData: geminiUsageData, forMenuBar: true)
            var groups: [(provider: ProviderType, icons: [NSImage])] = []
            if let data = usageData {
                let claudeIcons = allTypes.filter { $0.provider == .claude }
                    .compactMap { createIconForType($0, data: data, isMonochrome: isMonochrome, button: button) }
                groups.append((.claude, claudeIcons))
            }
            if let codex = codexUsageData {
                let codexTypes = allTypes.filter { $0.provider == .codex }
                groups.append((.codex, buildCodexIcons(codex: codex, types: codexTypes, isMonochrome: isMonochrome, button: button)))
            }
            if let gemini = geminiUsageData {
                let geminiTypes = allTypes.filter { $0.provider == .gemini }
                groups.append((.gemini, buildGeminiIcons(gemini: gemini, types: geminiTypes, isMonochrome: isMonochrome, button: button)))
            }
            return createProviderGroupsIcon(groups: groups, isMonochrome: isMonochrome)
        }

        // No data yet: an empty 0% ring (never flipped to "100 left", which would misread as available)
        if settings.iconDisplayMode == .none {
            return createMenuBarDividerIcon(isMonochrome: isMonochrome)
        }
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        let placeholder = displayState(usedPercentage: 0, isPlaceholder: true)
        return isMonochrome
            ? createCircleTemplateImage(state: placeholder, size: size, button: button, removeBackground: true)
            : createCircleImage(state: placeholder, size: size, button: button, removeBackground: true)
    }

    // MARK: - Multi-Provider Icon Creation

    /// Provider-group icon: [brand] + [metrics] per provider, e.g. Claude, Codex, Gemini.
    /// With a single group this is that provider's own icon (e.g. Codex-only, Gemini-only).
    private func createProviderGroupsIcon(
        groups: [(provider: ProviderType, icons: [NSImage])],
        isMonochrome: Bool
    ) -> NSImage {
        let isSingleProvider = groups.count == 1

        switch settings.iconDisplayMode {
        case .none:
            return createMenuBarDividerIcon(isMonochrome: isMonochrome)

        case .iconOnly:
            let brand: NSImage?
            if isSingleProvider, let only = groups.first {
                brand = createProviderBrandIcon(only.provider, isMonochrome: isMonochrome, size: providerBrandIconSize)
            } else {
                brand = createProviderBrandIcon(.claude, isMonochrome: isMonochrome, size: providerBrandIconSize)
            }
            return brand ?? createSimpleCircleIcon()

        case .percentageOnly, .both:
            var icons: [NSImage] = []
            for group in groups where !group.icons.isEmpty {
                if settings.iconDisplayMode == .both {
                    if let brand = createProviderBrandIcon(group.provider, isMonochrome: isMonochrome, size: providerBrandIconSize) {
                        icons.append(brand)
                    }
                } else if !icons.isEmpty {
                    icons.append(createMenuBarDividerIcon(isMonochrome: isMonochrome))
                }
                icons.append(contentsOf: group.icons)
            }
            if icons.isEmpty { return createSimpleCircleIcon() }
            let combined = icons.count == 1 ? icons[0] : combineIcons(icons, spacing: isSingleProvider ? 3.0 : 2.0, height: metricIconSize)
            combined.isTemplate = isMonochrome
            return combined
        }
    }

    /// Gemini metric icons (5-hour solid ring, weekly dashed ring).
    private func buildGeminiIcons(gemini: GeminiUsageData, types: [LimitType], isMonochrome: Bool, button: NSStatusBarButton?) -> [NSImage] {
        let showPlaceholder = settings.displayMode == .custom
        return types.compactMap { type -> NSImage? in
            let real: Double?
            switch type {
            case .geminiFiveHour: real = gemini.fiveHour?.percentage
            case .geminiWeekly: real = gemini.weekly?.percentage
            case .antigravityThirdPartyFiveHour: real = gemini.thirdPartyFiveHour?.percentage
            case .antigravityThirdPartyWeekly: real = gemini.thirdPartyWeekly?.percentage
            default: return nil
            }
            guard let percentage = real ?? (showPlaceholder ? 0 : nil) else { return nil }
            return createGeminiIcon(type: type, percentage: percentage, isPlaceholder: real == nil, isMonochrome: isMonochrome, button: button)
        }
    }

    func createGeminiIcon(type: LimitType, percentage: Double, isPlaceholder: Bool = false, isMonochrome: Bool, button: NSStatusBarButton?) -> NSImage? {
        let removeBackground = settings.iconStyleMode == .colorTranslucent
        let size = NSSize(width: metricIconSize, height: metricIconSize)
        let state = displayState(usedPercentage: percentage, isPlaceholder: isPlaceholder)
        switch type {
        case .geminiFiveHour:
            if isMonochrome {
                return createCircleTemplateImage(state: state, size: size, button: button, removeBackground: true)
            }
            let color = UsageColorScheme.geminiFiveHourColorAdaptive(percentage, for: button)
            return createCircleImage(state: state, size: size, colorOverride: color, button: button, removeBackground: removeBackground)
        case .geminiWeekly:
            if isMonochrome {
                return createCircleTemplateImage(state: state, size: size, useSevenDayStyle: true, button: button, removeBackground: true)
            }
            let color = UsageColorScheme.geminiWeeklyColorAdaptive(percentage, for: button)
            return createCircleImage(state: state, size: size, colorOverride: color, useDashedStyle: true, button: button, removeBackground: removeBackground)
        case .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly:
            let weekly = type == .antigravityThirdPartyWeekly
            if isMonochrome {
                return createCircleTemplateImage(state: state, size: size, useSevenDayStyle: weekly, button: button, removeBackground: true)
            }
            let color = UsageColorScheme.antigravityThirdPartyColorAdaptive(percentage, for: button)
            return createCircleImage(state: state, size: size, colorOverride: color, useDashedStyle: weekly, button: button, removeBackground: removeBackground)
        default:
            return nil
        }
    }

    /// 构建 Codex 指标图标列表
    private func buildCodexIcons(codex: CodexUsageData, types: [LimitType], isMonochrome: Bool, button: NSStatusBarButton?) -> [NSImage] {
        let showPlaceholder = settings.displayMode == .custom
        return types.compactMap { type -> NSImage? in
            switch type {
            case .codexPrimary:
                let percentage = codex.primary?.percentage ?? (showPlaceholder ? 0 : nil)
                return percentage.flatMap { createCodexIcon(type: type, percentage: $0, isMonochrome: isMonochrome, button: button) }
            case .codexSecondary:
                let percentage = codex.secondary?.percentage ?? (showPlaceholder ? 0 : nil)
                return percentage.flatMap { createCodexIcon(type: type, percentage: $0, isMonochrome: isMonochrome, button: button) }
            case .codexExtraUsage:
                // 额外用量不走 createCodexIcon：它没有百分比可画，只有余额点数
                guard let extra = codex.extraUsage, extra.enabled, let text = Self.codexExtraUsageBadgeText(extra) else {
                    guard showPlaceholder else { return nil }
                    return createCodexExtraUsageIcon(text: "-", isExhausted: false, isMonochrome: isMonochrome, button: button)
                }
                return createCodexExtraUsageIcon(text: text, isExhausted: extra.isExhausted, isMonochrome: isMonochrome, button: button)
            default:
                return nil
            }
        }
    }

    /// 创建 Provider 品牌图标（用于多 Provider 模式下的视觉分组）
    private func createProviderBrandIcon(_ provider: ProviderType, isMonochrome: Bool, size: CGFloat = 14) -> NSImage? {
        switch provider {
        case .claude:
            let iconName = isMonochrome ? "AppIconReverse" : "AppIcon"
            return ImageHelper.createSquareIcon(named: iconName, size: size, isTemplate: isMonochrome)
        case .codex:
            let iconName = isMonochrome ? "CodexIconReverse" : "CodexIcon"
            return ImageHelper.createSquareIcon(named: iconName, size: size, isTemplate: isMonochrome, sourceInset: isMonochrome ? 0 : 2)
        case .gemini:
            return ImageHelper.createGeminiIcon(size: size, isTemplate: isMonochrome)
        }
    }

    // MARK: - Icon Drawing - Colored Mode (彩色模式)

    private func createCircleImage(state: UsageDisplayMode.State, size: NSSize, useSevenDayColor: Bool = false, colorOverride: NSColor? = nil, useDashedStyle: Bool = false, button: NSStatusBarButton?, removeBackground: Bool = false) -> NSImage {
        // 配色按已用量、弧长与数字按显示口径，见 UsageDisplayMode.State
        let percentage = state.usedPercentage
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

        NSColor.gray.withAlphaComponent(0.5).setStroke()
        let backgroundPath = NSBezierPath()
        backgroundPath.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360, clockwise: false)
        backgroundPath.lineWidth = 1.5

        // 7天/Codex secondary 限制使用虚线以区分实线圆
        if useSevenDayColor || useDashedStyle {
            let dashPattern: [CGFloat] = [3, 1]
            backgroundPath.setLineDash(dashPattern, count: dashPattern.count, phase: 0)
        }

        backgroundPath.stroke()

        // 配色始终按已用量算：余量模式下 90% 已用仍是红色，警示语义不被口径切换反转
        let color: NSColor
        if let override = colorOverride {
            color = override
        } else {
            color = useSevenDayColor ? UsageColorScheme.sevenDayColorAdaptive(percentage, for: button) : UsageColorScheme.fiveHourColorAdaptive(percentage, for: button)
        }
        color.setStroke()

        let progressPath = NSBezierPath()
        let lineWidth: CGFloat = 2.5

        // 计算进度角度（与 Popover 大圆环同口径，见 UsageDisplayMode）
        let displayedPercentage = state.displayedPercentage
        let fill = state.fill
        let baseAngle = CGFloat(fill.length) * 360
        // 12 点为 90°、顺时针推进；余量模式下起点落在已用弧的末端而非 12 点
        let anchorAngle = 90 - CGFloat(fill.from) * 360
        let circumference = 2 * CGFloat.pi * radius  // 圆周长
        let capAngle = (lineWidth / circumference) * 360  // 圆头延伸对应的角度

        let progressAngle: CGFloat
        let startAngle: CGFloat

        if displayedPercentage >= 100 {
            // 100%: 使用完整角度和固定起点，因为 .butt 端点无延伸
            progressAngle = baseAngle
            startAngle = anchorAngle
        } else {
            // 5小时/7天限制：使用渐进式减法，保持起点固定，实现平滑增长
            // 减去的角度随百分比线性增加，在50%时完成完整减法，50%-100%显示完全精确
            progressAngle = baseAngle - capAngle * min(1.0, CGFloat(displayedPercentage / 50.0))
            startAngle = anchorAngle - capAngle / 2 + 0.5
        }

        let endAngle = startAngle - progressAngle

        progressPath.appendArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
        progressPath.lineWidth = lineWidth
        // 100%时使用平头让圆环完美闭合，其他进度使用圆头
        progressPath.lineCapStyle = displayedPercentage >= 100 ? .butt : .round
        progressPath.stroke()

        let fontSize: CGFloat = displayedPercentage >= 100 ? size.width * 0.275 : size.width * 0.4
        let font = NSFont.systemFont(ofSize: fontSize, weight: displayedPercentage >= 100 ? .bold : .semibold)
        let text = "\(Int(displayedPercentage))"
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UsageColorScheme.menuBarIconTextColor(for: button),
            .paragraphStyle: paragraphStyle
        ]
        let textSize = text.size(withAttributes: attrs)
        let textOrigin = NSPoint(x: center.x - textSize.width / 2, y: center.y - textSize.height / 2)
        text.draw(at: textOrigin, withAttributes: attrs)

        image.unlockFocus()
        return image
    }

    // MARK: - Icon Drawing - Template Mode (单色模式)

    private func createCircleTemplateImage(state: UsageDisplayMode.State, size: NSSize, useSevenDayStyle: Bool = false, button: NSStatusBarButton? = nil, removeBackground: Bool = false) -> NSImage {
        // 单色模板由系统按菜单栏前景色统一上色，不看已用量，只取显示口径
        let image = NSImage(size: size)
        image.lockFocus()

        let center = NSPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) / 2 - 2

        NSColor.labelColor.withAlphaComponent(0.25).setStroke()
        let backgroundPath = NSBezierPath()
        backgroundPath.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360, clockwise: false)
        backgroundPath.lineWidth = 1.5

        // 7天限制使用虚线以区分5小时限制
        if useSevenDayStyle {
            let dashPattern: [CGFloat] = [3, 1]
            backgroundPath.setLineDash(dashPattern, count: dashPattern.count, phase: 0)
        }

        backgroundPath.stroke()

        NSColor.labelColor.setStroke()
        let progressPath = NSBezierPath()
        let lineWidth: CGFloat = 2.5

        // 计算进度角度（与 Popover 大圆环同口径，见 UsageDisplayMode）
        let displayedPercentage = state.displayedPercentage
        let fill = state.fill
        let baseAngle = CGFloat(fill.length) * 360
        // 12 点为 90°、顺时针推进；余量模式下起点落在已用弧的末端而非 12 点
        let anchorAngle = 90 - CGFloat(fill.from) * 360
        let circumference = 2 * CGFloat.pi * radius  // 圆周长
        let capAngle = (lineWidth / circumference) * 360  // 圆头延伸对应的角度

        let progressAngle: CGFloat
        let startAngle: CGFloat

        if displayedPercentage >= 100 {
            // 100%: 使用完整角度和固定起点，因为 .butt 端点无延伸
            progressAngle = baseAngle
            startAngle = anchorAngle
        } else {
            // 单色模式：使用渐进式减法，保持起点固定，实现平滑增长
            // 减去的角度随百分比线性增加，在50%时完成完整减法，50%-100%显示完全精确
            progressAngle = baseAngle - capAngle * min(1.0, CGFloat(displayedPercentage / 50.0))
            startAngle = anchorAngle - capAngle / 2 + 0.5
        }

        let endAngle = startAngle - progressAngle

        progressPath.appendArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
        progressPath.lineWidth = lineWidth
        // 100%时使用平头让圆环完美闭合，其他进度使用圆头
        progressPath.lineCapStyle = displayedPercentage >= 100 ? .butt : .round
        progressPath.stroke()

        let fontSize: CGFloat = displayedPercentage >= 100 ? size.width * 0.275 : size.width * 0.4
        let font = NSFont.systemFont(ofSize: fontSize, weight: displayedPercentage >= 100 ? .bold : .semibold)
        let text = "\(Int(displayedPercentage))"
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black, .paragraphStyle: paragraphStyle]
        let textSize = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: center.x - textSize.width / 2, y: center.y - textSize.height / 2), withAttributes: attrs)

        image.unlockFocus()
        image.isTemplate = true
        return image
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

    /// 根据限制类型和数据创建单个图标
    /// - Parameters:
    ///   - type: 限制类型
    ///   - data: 用量数据
    ///   - isMonochrome: 是否为单色模式
    ///   - button: 状态栏按钮
    /// - Returns: 图标图像
    func createIconForType(
        _ type: LimitType,
        data: UsageData,
        isMonochrome: Bool,
        button: NSStatusBarButton?
    ) -> NSImage? {
        // 根据主题模式决定是否移除背景
        // colorTranslucent: 移除背景（通透）
        // colorWithBackground: 保留背景（半透明白色）
        let removeBackground = settings.iconStyleMode == .colorTranslucent

        // 在自定义模式下，即使数据为 nil 也显示占位图标（0%）
        // 在智能模式下，数据为 nil 时返回 nil
        let showPlaceholder = settings.displayMode == .custom

        switch type {
        case .fiveHour:
            let realPercentage = data.fiveHour?.percentage
            guard let percentage = realPercentage ?? (showPlaceholder ? 0 : nil) else { return nil }
            let state = displayState(usedPercentage: percentage, isPlaceholder: realPercentage == nil)
            if isMonochrome {
                return createCircleTemplateImage(state: state, size: NSSize(width: metricIconSize, height: metricIconSize), button: button, removeBackground: true)
            } else {
                return createCircleImage(state: state, size: NSSize(width: metricIconSize, height: metricIconSize), button: button, removeBackground: removeBackground)
            }

        case .sevenDay:
            let realPercentage = data.sevenDay?.percentage
            guard let percentage = realPercentage ?? (showPlaceholder ? 0 : nil) else { return nil }
            let state = displayState(usedPercentage: percentage, isPlaceholder: realPercentage == nil)
            if isMonochrome {
                return createCircleTemplateImage(state: state, size: NSSize(width: metricIconSize, height: metricIconSize), useSevenDayStyle: true, button: button, removeBackground: true)
            } else {
                return createCircleImage(state: state, size: NSSize(width: metricIconSize, height: metricIconSize), useSevenDayColor: true, button: button, removeBackground: removeBackground)
            }

        case .opusWeekly:
            let realPercentage = data.opus?.percentage
            guard let percentage = realPercentage ?? (showPlaceholder ? 0 : nil) else { return nil }
            return ShapeIconRenderer.createVerticalRectangleIcon(state: displayState(usedPercentage: percentage, isPlaceholder: realPercentage == nil), canvasSize: metricIconSize, isMonochrome: isMonochrome, button: button, removeBackground: removeBackground)

        case .sonnetWeekly:
            let realPercentage = data.sonnet?.percentage
            guard let percentage = realPercentage ?? (showPlaceholder ? 0 : nil) else { return nil }
            return ShapeIconRenderer.createHorizontalRectangleIcon(state: displayState(usedPercentage: percentage, isPlaceholder: realPercentage == nil), canvasSize: metricIconSize, isMonochrome: isMonochrome, button: button, removeBackground: removeBackground)

        case .extraUsage:
            let realPercentage: Double?
            if let extraUsage = data.extraUsage, extraUsage.enabled {
                realPercentage = extraUsage.percentage
            } else {
                realPercentage = nil
            }
            guard let percentage = realPercentage ?? (showPlaceholder ? 0 : nil) else { return nil }
            return ShapeIconRenderer.createHexagonIcon(state: displayState(usedPercentage: percentage, isPlaceholder: realPercentage == nil), canvasSize: metricIconSize, isMonochrome: isMonochrome, button: button, removeBackground: removeBackground)

        case .codexPrimary, .codexSecondary, .codexExtraUsage, .geminiFiveHour, .geminiWeekly, .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly:
            // Codex and Gemini render from their own data (buildCodexIcons / buildGeminiIcons)
            return nil
        }
    }

    /// 根据 Codex 用量数据创建单个图标（Codex 专用，Phase 4 接入 UI）
    func createCodexIcon(
        type: LimitType,
        percentage: Double,
        isMonochrome: Bool,
        button: NSStatusBarButton?
    ) -> NSImage? {
        let removeBackground = settings.iconStyleMode == .colorTranslucent

        switch type {
        case .codexPrimary:
            if isMonochrome {
                return createCircleTemplateImage(state: displayState(usedPercentage: percentage), size: NSSize(width: metricIconSize, height: metricIconSize), button: button, removeBackground: true)
            }
            let color = UsageColorScheme.codexPrimaryColorAdaptive(percentage, for: button)
            return createCircleImage(state: displayState(usedPercentage: percentage), size: NSSize(width: metricIconSize, height: metricIconSize), colorOverride: color, button: button, removeBackground: removeBackground)

        case .codexSecondary:
            if isMonochrome {
                return createCircleTemplateImage(state: displayState(usedPercentage: percentage), size: NSSize(width: metricIconSize, height: metricIconSize), useSevenDayStyle: true, button: button, removeBackground: true)
            }
            let color = UsageColorScheme.codexSecondaryColorAdaptive(percentage, for: button)
            return createCircleImage(state: displayState(usedPercentage: percentage), size: NSSize(width: metricIconSize, height: metricIconSize), colorOverride: color, useDashedStyle: true, button: button, removeBackground: removeBackground)

        default:
            return nil
        }
    }

    /// Codex 额外用量徽章（六边形 + 余额点数）。
    ///
    /// 和另外两个 Codex 指标不同，它不画进度弧——credits 是没有限额的预付钱包，画不出
    /// 诚实的比例，详见 `CodexExtraUsageData.percentage` 的注释。
    func createCodexExtraUsageIcon(
        text: String,
        isExhausted: Bool,
        isMonochrome: Bool,
        button: NSStatusBarButton?
    ) -> NSImage? {
        ShapeIconRenderer.createHexagonBadgeIcon(
            text: text,
            canvasSize: metricIconSize,
            isMonochrome: isMonochrome,
            color: UsageColorScheme.codexExtraUsageBadgeColorAdaptive(isExhausted: isExhausted, for: button),
            button: button,
            removeBackground: settings.iconStyleMode == .colorTranslucent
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
