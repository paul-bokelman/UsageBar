//
//  UsageDetailView+Helpers.swift
//  UsageBar
//
//  Created by Claude Code on 2025-12-18.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import SwiftUI

// MARK: - Helper Methods Extension

// MARK: - Spinning

/// Continuous rotation for loading indicators. Driven by a TimelineView so only the spinning view
/// redraws each frame (a @State angle on the popover root used to re-render everything at 60 Hz).
struct SpinningModifier: ViewModifier {
    /// Turns per second; negative spins counter-clockwise
    let speed: Double
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            TimelineView(.animation) { context in
                let seconds = context.date.timeIntervalSinceReferenceDate
                content.rotationEffect(.degrees((seconds * 360 * speed).truncatingRemainder(dividingBy: 360)))
            }
        } else {
            content
        }
    }
}

extension View {
    func spinning(speed: Double = 1, active: Bool = true) -> some View {
        modifier(SpinningModifier(speed: speed, active: active))
    }
}

extension UsageDetailView {

    /// 加载动画视图
    /// 根据claudeAnimationType返回不同的加载效果
    @ViewBuilder
    func loadingAnimation() -> some View {
        switch claudeAnimationType {
        case .rainbow:
            rainbowLoadingAnimation()
        case .dashed:
            dashedLoadingAnimation()
        case .pulse:
            pulseLoadingAnimation()
        }
    }

    /// 效果1：彩虹渐变旋转（推荐）
    func rainbowLoadingAnimation() -> some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                AngularGradient(
                    gradient: Gradient(colors: [.blue, .purple, .pink, .orange, .blue]),
                    center: .center
                ),
                style: StrokeStyle(lineWidth: 10, lineCap: .round)
            )
            .frame(width: 100, height: 100)
            .spinning()
    }

    /// 效果2：虚线旋转
    func dashedLoadingAnimation() -> some View {
        Circle()
            .trim(from: 0, to: 1)
            .stroke(
                Color.blue,
                style: StrokeStyle(lineWidth: 10, lineCap: .round, dash: [10, 8])
            )
            .frame(width: 100, height: 100)
            .spinning()
    }

    /// 效果3：脉冲效果
    func pulseLoadingAnimation() -> some View {
        ZStack {
            // 内圈 - 快速脉冲
            Circle()
                .trim(from: 0, to: 0.6)
                .stroke(
                    Color.blue.opacity(0.8),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .frame(width: 90, height: 90)
                .spinning()

            // 外圈 - 慢速脉冲
            Circle()
                .trim(from: 0, to: 0.4)
                .stroke(
                    Color.blue.opacity(0.4),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .frame(width: 100, height: 100)
                .spinning(speed: -0.7)
        }
    }

    /// 外侧圆环的彩虹加载动画（逆时针旋转）
    func outerRainbowLoadingAnimation() -> some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                AngularGradient(
                    gradient: Gradient(colors: [.blue, .purple, .pink, .orange, .blue]),
                    center: .center
                ),
                style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
            .frame(width: 114, height: 114)
            .spinning(speed: -1)  // 逆时针旋转
    }

    /// 外侧圆环的虚线加载动画（逆时针旋转）
    func outerDashedLoadingAnimation() -> some View {
        Circle()
            .trim(from: 0, to: 1)
            .stroke(
                Color.purple,  // 使用紫色系与7天限制主题一致
                style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [8, 6])
            )
            .frame(width: 114, height: 114)
            .spinning(speed: -1)  // 逆时针旋转
    }

    /// 外侧圆环的脉冲加载动画（逆时针旋转）
    func outerPulseLoadingAnimation() -> some View {
        Circle()
            .trim(from: 0, to: 0.4)
            .stroke(
                Color.purple.opacity(0.6),  // 使用紫色系与7天限制主题一致
                style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
            .frame(width: 114, height: 114)
            .spinning(speed: -0.7)  // 慢速逆时针旋转
    }

    /// 外侧圆环加载动画视图（根据claudeAnimationType返回对应效果）
    @ViewBuilder
    func outerLoadingAnimation() -> some View {
        switch claudeAnimationType {
        case .rainbow:
            outerRainbowLoadingAnimation()
        case .dashed:
            outerDashedLoadingAnimation()
        case .pulse:
            outerPulseLoadingAnimation()
        }
    }

    // MARK: - Primary Limit Selection

    /// 根据用户选择的显示类型确定主要限制数据
    /// - Parameters:
    ///   - data: 用量数据
    ///   - activeTypes: 当前激活的显示类型
    /// - Returns: 主要限制的数据
    func getPrimaryLimitData(data: UsageData, activeTypes: [LimitType]) -> UsageData.LimitData? {
        // 在自定义模式下，即使数据为 nil 也显示占位数据（0%）
        let showPlaceholder = UserSettings.shared.shouldShowCustomPlaceholderInPopover
        let placeholderData = UsageData.LimitData(percentage: 0, resetsAt: nil)

        // 从激活的类型中找到第一个圆形类型
        if activeTypes.contains(.fiveHour) {
            if let fiveHour = data.fiveHour {
                return fiveHour
            } else if showPlaceholder {
                return placeholderData
            }
        } else if activeTypes.contains(.sevenDay) {
            if let sevenDay = data.sevenDay {
                return sevenDay
            } else if showPlaceholder {
                return placeholderData
            }
        }
        // 如果没有圆形类型，返回nil
        return nil
    }

    /// 根据用户选择的显示类型确定主要限制的颜色
    /// - Parameters:
    ///   - data: 用量数据
    ///   - activeTypes: 当前激活的显示类型
    /// - Returns: 主要限制的颜色
    func colorForPrimaryByActiveTypes(data: UsageData, activeTypes: [LimitType]) -> Color {
        // 从激活的类型中找到第一个圆形类型并返回对应颜色
        if activeTypes.contains(.fiveHour) {
            if let fiveHour = data.fiveHour {
                return colorForPercentage(fiveHour.percentage)
            } else {
                // 数据为 nil 时返回灰色
                return .gray
            }
        } else if activeTypes.contains(.sevenDay) {
            if let sevenDay = data.sevenDay {
                return colorForSevenDay(sevenDay.percentage)
            } else {
                return .gray
            }
        }
        return .gray
    }

    // MARK: - Color Methods

    /// 根据使用百分比返回对应的颜色
    /// - 0-70%: 绿色（安全）
    /// - 70-90%: 橙色（警告）
    /// - 90-100%: 红色（危险）
    /// 根据5小时限制使用百分比返回对应的颜色
    /// - Parameter percentage: 当前使用百分比
    /// - Returns: 对应的状态颜色
    /// - Note: 使用统一配色方案 (绿→橙→红)
    func colorForPercentage(_ percentage: Double) -> Color {
        return UsageColorScheme.fiveHourColorSwiftUI(percentage)
    }

    /// 根据7天限制使用百分比返回配色
    /// - Parameter percentage: 当前使用百分比
    /// - Returns: 对应的状态颜色
    /// - Note: 使用统一配色方案 (青蓝→蓝紫→深紫)
    func colorForSevenDay(_ percentage: Double) -> Color {
        return UsageColorScheme.sevenDayColorSwiftUI(percentage)
    }


    // MARK: - Text Helper Methods
}
