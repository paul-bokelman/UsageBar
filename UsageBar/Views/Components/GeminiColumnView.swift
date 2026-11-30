//
//  GeminiColumnView.swift
//  UsageBar
//
//  Gemini usage column: a 5-hour ring with the weekly window as the thin outer
//  ring, then one row per active limit. Mirrors CodexColumnView.
//

import SwiftUI

struct GeminiColumnView: View {
    let geminiUsageData: GeminiUsageData
    @Binding var showRemainingMode: Bool
    let refreshState: RefreshState
    @Binding var animationType: UsageDetailView.LoadingAnimationType
    @Binding var rotationAngle: Double
    var onRefresh: (() -> Void)?
    var onAnimationHint: ((String) -> Void)?
    var onToggleRemainingMode: (() -> Void)?

    private var activeTypes: [LimitType] {
        UserSettings.shared.getActiveDisplayTypes(usageData: nil, geminiUsageData: geminiUsageData)
            .filter { $0.provider == .gemini }
    }

    private var primaryRingType: LimitType? {
        if activeTypes.contains(.geminiFiveHour) { return .geminiFiveHour }
        if activeTypes.contains(.geminiWeekly) { return .geminiWeekly }
        return nil
    }

    private var primaryRingData: GeminiUsageData.LimitData? {
        let placeholder = GeminiUsageData.LimitData(percentage: 0, resetsAt: nil)
        let showPlaceholder = UserSettings.shared.shouldShowCustomPlaceholderInPopover
        switch primaryRingType {
        case .geminiFiveHour:
            return geminiUsageData.fiveHour ?? (showPlaceholder ? placeholder : nil)
        case .geminiWeekly:
            return geminiUsageData.weekly ?? (showPlaceholder ? placeholder : nil)
        default:
            return nil
        }
    }

    private var showWeeklyOuterRing: Bool {
        primaryRingType == .geminiFiveHour && activeTypes.contains(.geminiWeekly) && geminiUsageData.weekly != nil
    }

    private var isRefreshing: Bool {
        refreshState.isRefreshingProvider(.gemini)
    }

    var body: some View {
        VStack(spacing: 15) {
            Group {
                switch UserSettings.shared.graphDisplayType {
                case .ring:
                    ringView
                        .frame(height: 114)
                        .contentShape(Circle())
                case .pace:
                    PaceGraphView(
                        geminiUsageData: geminiUsageData,
                        activeDisplayTypes: activeTypes,
                        isRefreshing: isRefreshing,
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
                guard UserSettings.shared.graphDisplayType == .ring else { return }
                let allTypes = UsageDetailView.LoadingAnimationType.allCases
                let currentIndex = allTypes.firstIndex(of: animationType) ?? 0
                animationType = allTypes[(currentIndex + 1) % allTypes.count]
                onAnimationHint?(animationType.name)
            }

            VStack(spacing: 5) {
                ForEach(activeTypes, id: \.self) { type in
                    UnifiedLimitRow(
                        type: type,
                        geminiData: geminiUsageData,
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

    @ViewBuilder
    private var ringView: some View {
        ZStack {
            if let primary = primaryRingData {
                let primaryRange = UsageRingDisplay.displayedTrimRange(
                    usedPercentage: primary.percentage,
                    showRemainingMode: showRemainingMode
                )

                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                    .frame(width: 100, height: 100)

                if isRefreshing {
                    loadingAnimation()
                } else {
                    UsageRingArc(primaryRange)
                        .stroke(primaryRingColor(for: primary.percentage),
                                style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .frame(width: 100, height: 100)
                        .rotationEffect(.degrees(-90))
                        .animation(UsageRingDisplay.toggleAnimation, value: primaryRange)
                }

                if showWeeklyOuterRing, let weekly = geminiUsageData.weekly {
                    let weeklyRange = UsageRingDisplay.displayedTrimRange(
                        usedPercentage: weekly.percentage,
                        showRemainingMode: showRemainingMode
                    )

                    Circle()
                        .stroke(Color.gray.opacity(0.15), lineWidth: 3)
                        .frame(width: 114, height: 114)

                    if isRefreshing {
                        outerLoadingAnimation()
                    } else {
                        UsageRingArc(weeklyRange)
                            .stroke(UsageColorScheme.geminiWeeklyColorSwiftUI(weekly.percentage),
                                    style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .frame(width: 114, height: 114)
                            .rotationEffect(.degrees(-90))
                            .animation(UsageRingDisplay.toggleAnimation, value: weeklyRange)
                    }
                }

                DetailUsageRingCenterText(
                    usedPercentage: primary.percentage,
                    showRemainingMode: showRemainingMode
                )
            }
        }
    }

    private func primaryRingColor(for percentage: Double) -> Color {
        primaryRingType == .geminiWeekly
            ? UsageColorScheme.geminiWeeklyColorSwiftUI(percentage)
            : UsageColorScheme.geminiFiveHourColorSwiftUI(percentage)
    }

    // MARK: - Loading animations

    private var brand: [Color] { UsageColorScheme.geminiBrandGradient }
    private let rose = UsageColorScheme.geminiFiveHourColorSwiftUI(0, opacity: 1)
    private let amber = UsageColorScheme.geminiWeeklyColorSwiftUI(0, opacity: 1)
    private let amberDark = UsageColorScheme.geminiWeeklyColorSwiftUI(80, opacity: 1)

    @ViewBuilder
    private func loadingAnimation() -> some View {
        switch animationType {
        case .rainbow:
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    AngularGradient(gradient: Gradient(colors: brand + [brand[0]]), center: .center),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .frame(width: 100, height: 100)
                .rotationEffect(.degrees(rotationAngle))
        case .dashed:
            Circle()
                .stroke(rose, style: StrokeStyle(lineWidth: 10, lineCap: .round, dash: [10, 8]))
                .frame(width: 100, height: 100)
                .rotationEffect(.degrees(rotationAngle))
        case .pulse:
            ZStack {
                Circle()
                    .trim(from: 0, to: 0.6)
                    .stroke(rose.opacity(0.8), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 90, height: 90)
                    .rotationEffect(.degrees(rotationAngle))
                Circle()
                    .trim(from: 0, to: 0.4)
                    .stroke(rose.opacity(0.4), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(-rotationAngle * 0.7))
            }
        }
    }

    @ViewBuilder
    private func outerLoadingAnimation() -> some View {
        switch animationType {
        case .rainbow:
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    AngularGradient(gradient: Gradient(colors: [amber, amberDark, amber]), center: .center),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: 114, height: 114)
                .rotationEffect(.degrees(-rotationAngle))
        case .dashed:
            Circle()
                .stroke(amberDark, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [8, 6]))
                .frame(width: 114, height: 114)
                .rotationEffect(.degrees(-rotationAngle))
        case .pulse:
            Circle()
                .trim(from: 0, to: 0.4)
                .stroke(amberDark.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 114, height: 114)
                .rotationEffect(.degrees(-rotationAngle * 0.7))
        }
    }
}
