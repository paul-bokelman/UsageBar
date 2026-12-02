//
//  CodexColumnView.swift
//  UsageBar
//

import SwiftUI

/// Codex 用量列视图（双 Provider 模式右列）
struct CodexColumnView: View {
    let codexUsageData: CodexUsageData
    @Binding var showRemainingMode: Bool
    let refreshState: RefreshState
    @Binding var animationType: UsageDetailView.LoadingAnimationType
    var onRefresh: (() -> Void)?
    var onAnimationHint: ((String) -> Void)?
    var onToggleRemainingMode: (() -> Void)?

    private var activeCodexTypes: [LimitType] {
        UserSettings.shared.getActiveDisplayTypes(usageData: nil, codexUsageData: codexUsageData)
            .filter { $0.provider == .codex }
    }

    private var primaryRingType: LimitType? {
        if activeCodexTypes.contains(.codexPrimary) {
            return .codexPrimary
        }
        if activeCodexTypes.contains(.codexSecondary) {
            return .codexSecondary
        }
        return nil
    }

    private var primaryRingData: CodexUsageData.LimitData? {
        let placeholder = CodexUsageData.LimitData(percentage: 0, resetsAt: nil)

        switch primaryRingType {
        case .codexPrimary:
            return codexUsageData.primary
        case .codexSecondary:
            return codexUsageData.secondary
        default:
            return nil
        }
    }

    private var secondaryData: CodexUsageData.LimitData? { codexUsageData.secondary }

    private var showSecondaryRing: Bool {
        primaryRingType == .codexPrimary && activeCodexTypes.contains(.codexSecondary) && secondaryData != nil
    }

    private var isCodexRefreshing: Bool {
        refreshState.isRefreshingProvider(.codex)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 15) {
            // 圆环区域
            // 根据用户设置选择圆环图或节奏图
            Group {
                switch UserSettings.shared.preferences(for: .codex).graph {
                case .ring:
                    ZStack {
                        if let primary = primaryRingData {
                            let primaryColor = primaryRingColor(for: primary.percentage)
                            let primaryRange = UsageRingDisplay.displayedTrimRange(
                                usedPercentage: primary.percentage,
                                showRemainingMode: showRemainingMode
                            )

                            // 背景圆环
                            Circle()
                                .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                                .frame(width: 100, height: 100)

                            // 主进度条（刷新中显示加载动画）
                            if isCodexRefreshing {
                                codexLoadingAnimation()
                            } else {
                                UsageRingArc(primaryRange)
                                    .stroke(
                                        primaryColor,
                                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                                    )
                                    .frame(width: 100, height: 100)
                                    .rotationEffect(.degrees(-90))
                                    .animation(
                                        UsageRingDisplay.toggleAnimation,
                                        value: primaryRange
                                    )
                            }

                            // 外层细圆环（Secondary / 7天）
                            if showSecondaryRing, let secondary = secondaryData {
                                let secondaryRange = UsageRingDisplay.displayedTrimRange(
                                    usedPercentage: secondary.percentage,
                                    showRemainingMode: showRemainingMode
                                )

                                Circle()
                                    .stroke(Color.gray.opacity(0.15), lineWidth: 3)
                                    .frame(width: 114, height: 114)

                                if isCodexRefreshing {
                                    codexOuterLoadingAnimation()
                                } else {
                                    UsageRingArc(secondaryRange)
                                        .stroke(
                                            UsageColorScheme.codexSecondaryColorSwiftUI(secondary.percentage),
                                            style: StrokeStyle(lineWidth: 3, lineCap: .round)
                                        )
                                        .frame(width: 114, height: 114)
                                        .rotationEffect(.degrees(-90))
                                        .animation(
                                            UsageRingDisplay.toggleAnimation,
                                            value: secondaryRange
                                        )
                                }
                            }

                            // 中心百分比
                            DetailUsageRingCenterText(
                                usedPercentage: primary.percentage,
                                showRemainingMode: showRemainingMode
                            )
                        }
                    }
                    .frame(height: 114)
                    .contentShape(Circle())
                case .pace:
                    PaceGraphView(
                        codexUsageData: codexUsageData,
                        activeDisplayTypes: activeCodexTypes,
                        isRefreshing: isCodexRefreshing,
                        showRemainingMode: showRemainingMode
                    )
                    .frame(height: 114)
                    .contentShape(Rectangle())
                }
            }
            .onTapGesture {
                if refreshState.canRefresh && !refreshState.isRefreshing {
                    onRefresh?()
                }
            }
            .onLongPressGesture(minimumDuration: 3.0) {
                // 长按圆环切换动画类型（仅圆环图有效）
                guard UserSettings.shared.preferences(for: .codex).graph == .ring else { return }
                let allTypes = UsageDetailView.LoadingAnimationType.allCases
                let currentIndex = allTypes.firstIndex(of: animationType) ?? 0
                animationType = allTypes[(currentIndex + 1) % allTypes.count]

                onAnimationHint?(animationType.name)
            }

            // 限制行
            VStack(spacing: 5) {
                ForEach(activeCodexTypes, id: \.self) { type in
                    UnifiedLimitRow(
                        type: type,
                        codexData: codexUsageData,
                        showRemainingMode: showRemainingMode
                    )
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onToggleRemainingMode?()
            }
            .padding(.horizontal, 14)
        }
    }

    private func primaryRingColor(for percentage: Double) -> Color {
        if primaryRingType == .codexSecondary {
            return UsageColorScheme.codexSecondaryColorSwiftUI(percentage)
        }
        return UsageColorScheme.codexPrimaryColorSwiftUI(percentage)
    }

    // MARK: - Loading Animations

    // The palette's three usage tiers, so loading follows the provider's colors
    private let codexPrimaryColor = UsageColorScheme.codexPrimaryColorSwiftUI(0, opacity: 1)
    private let codexPrimaryDark = UsageColorScheme.codexPrimaryColorSwiftUI(80, opacity: 1)
    private let codexSecondaryColor = UsageColorScheme.codexSecondaryColorSwiftUI(0, opacity: 1)
    private let codexSecondaryDark = UsageColorScheme.codexSecondaryColorSwiftUI(80, opacity: 1)
    private let codexSecondaryDeep = UsageColorScheme.codexSecondaryColorSwiftUI(95, opacity: 1)

    @ViewBuilder
    private func codexLoadingAnimation() -> some View {
        switch animationType {
        case .rainbow:
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [codexPrimaryColor, codexPrimaryDark, .cyan, codexPrimaryColor]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .frame(width: 100, height: 100)
                .spinning()
        case .dashed:
            Circle()
                .trim(from: 0, to: 1)
                .stroke(codexPrimaryColor, style: StrokeStyle(lineWidth: 10, lineCap: .round, dash: [10, 8]))
                .frame(width: 100, height: 100)
                .spinning()
        case .pulse:
            ZStack {
                Circle()
                    .trim(from: 0, to: 0.6)
                    .stroke(codexPrimaryColor.opacity(0.8), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 90, height: 90)
                    .spinning()
                Circle()
                    .trim(from: 0, to: 0.4)
                    .stroke(codexPrimaryColor.opacity(0.4), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 100, height: 100)
                    .spinning(speed: -0.7)
            }
        }
    }

    @ViewBuilder
    private func codexOuterLoadingAnimation() -> some View {
        switch animationType {
        case .rainbow:
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [codexSecondaryColor, codexSecondaryDark, codexSecondaryDeep, codexSecondaryColor]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: 114, height: 114)
                .spinning(speed: -1)
        case .dashed:
            Circle()
                .trim(from: 0, to: 1)
                .stroke(codexSecondaryDark, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [8, 6]))
                .frame(width: 114, height: 114)
                .spinning(speed: -1)
        case .pulse:
            Circle()
                .trim(from: 0, to: 0.4)
                .stroke(codexSecondaryDark.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 114, height: 114)
                .spinning(speed: -0.7)
        }
    }
}
