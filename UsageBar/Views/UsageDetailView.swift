//
//  UsageDetailView.swift
//  UsageBar
//

import SwiftUI

/// 用量详情视图
/// 显示 Claude 的当前使用情况，包括百分比进度条、倒计时和重置时间
struct UsageDetailView: View {
    /// Observed directly: any published change re-renders the popover (no mirrored copies or bindings)
    @ObservedObject var data: DataRefreshManager
    @ObservedObject var refreshState: RefreshState
    /// Badges the gear when a background check found an update
    @ObservedObject private var updater = AppUpdater.shared
    /// 菜单操作回调
    var onMenuAction: ((MenuAction) -> Void)? = nil

    var usageData: UsageData? { data.usageData }
    var codexUsageData: CodexUsageData? { data.codexUsageData }
    var geminiUsageData: GeminiUsageData? { data.geminiUsageData }
    var errorMessage: String? { data.errorMessage }
    /// Auth errors take over the column with a sign-in prompt; transient errors (rate limit, network)
    /// keep cached data visible with a small warning next to the title
    var errorRequiresAuthAction: Bool { data.errorRequiresAuthAction }
    var codexErrorMessage: String? { data.codexErrorMessage }
    var codexErrorRequiresAuthAction: Bool { data.codexErrorRequiresAuthAction }
    /// All three Codex refresh tiers failed; the user has to sign in again
    var codexNeedsRelogin: Bool { data.codexNeedsRelogin }
    var geminiErrorMessage: String? { data.geminiErrorMessage }
    var geminiErrorRequiresAuthAction: Bool { data.geminiErrorRequiresAuthAction }

    /// 加载动画效果类型
    enum LoadingAnimationType: Int, CaseIterable {
        case rainbow = 0   // 彩虹渐变旋转
        case dashed = 1    // 虚线旋转
        case pulse = 2     // 脉冲效果

        var name: String {
            switch self {
            case .rainbow: return L.LoadingAnimation.rainbow
            case .dashed: return L.LoadingAnimation.dashed
            case .pulse: return L.LoadingAnimation.pulse
            }
        }
    }

    // Claude 列加载动画类型（可长按圆环切换）
    @State var claudeAnimationType: LoadingAnimationType = .rainbow
    // Codex 列加载动画类型（独立）
    @State var codexAnimationType: LoadingAnimationType = .rainbow
    // Gemini column loading animation
    @State var geminiAnimationType: LoadingAnimationType = .rainbow

    /// 菜单操作类型
    enum MenuAction {
        case settings
        /// Settings, on About (where a waiting update is offered)
        case about
        /// Settings, on that provider's tab
        case account(ProviderType)
        case refresh
        case refreshClaude
        case claudeRelogin
        case refreshCodex
        case codexRelogin
        case refreshGemini
        case geminiRelogin
    }
    
    // 显示动画类型切换提示
    @State private var showAnimationTypeHint = false
    @State private var animationTypeHintName = ""
    @State private var animationTypeHintProvider: ProviderType?
    @State private var animationTypeHintDismissWorkItem: DispatchWorkItem?
    // 标题旁小叹号的说明当前为哪个 Provider 弹出；nil 表示未显示
    @State private var staleDataDetailProvider: ProviderType?
    // 显示模式切换（false: 已用量填充, true: 余量填充）
    // Per provider; the truth lives in UserSettings preferences (`showsRemaining`), which the menu bar reads.
    // 这里仍保留一份 @State，是为了让 popover 的切换动画走视图本地状态：
    // 若改成观察 UserSettings，它任何一个 @Published 变动都会重建整个 popover，
    // 正是本文件其它地方（如 TimelineView 那处注释）刻意避开的开销。
    @State private var remainingModes = UsageDetailView.storedRemainingModes()

    /// Claude's column; Codex and Gemini get bindings to their own entry
    private var showRemainingMode: Bool { remainingModes[.claude] ?? false }

    private static func storedRemainingModes() -> [ProviderType: Bool] {
        Dictionary(uniqueKeysWithValues: ProviderType.allCases.map { ($0, UserSettings.shared.preferences(for: $0).showsRemaining) })
    }

    private func remainingBinding(_ provider: ProviderType) -> Binding<Bool> {
        Binding(get: { remainingModes[provider] ?? false }, set: { remainingModes[provider] = $0 })
    }
    
    // MARK: - Body

    /// Provider columns shown in the popover, in display order.
    private var visibleProviders: [ProviderType] {
        let settings = UserSettings.shared
        var providers = settings.activeProviders.filter { provider in
            switch provider {
            case .claude:
                return true
            case .codex:
                return codexUsageData != nil || codexErrorMessage != nil || settings.hasValidCodexCredentials
            case .gemini:
                return geminiUsageData != nil || geminiErrorMessage != nil || settings.hasValidGeminiCredentials
            }
        }
        if providers.isEmpty {
            if codexUsageData != nil || codexErrorMessage != nil {
                providers = [.codex]
            } else if geminiUsageData != nil || geminiErrorMessage != nil {
                providers = [.gemini]
            } else {
                providers = [.claude]
            }
        }
        return providers
    }

    private var isMultiProviderActive: Bool {
        visibleProviders.count >= 2
    }

    private var isClaudeRefreshing: Bool {
        refreshState.isRefreshingProvider(.claude)
    }

    /// 获取当前 Claude 活动的显示类型
    private var activeDisplayTypes: [LimitType] {
        guard let data = usageData else { return [] }
        return UserSettings.shared.getActiveDisplayTypes(usageData: data)
            .filter { $0.provider == .claude }
    }

    /// 获取当前 Codex 活动的显示类型
    private var activeCodexDisplayTypes: [LimitType] {
        guard let codex = codexUsageData else { return [] }
        return UserSettings.shared.getActiveDisplayTypes(usageData: nil, codexUsageData: codex)
            .filter { $0.provider == .codex }
    }

    private var activeGeminiDisplayTypes: [LimitType] {
        guard let gemini = geminiUsageData else { return [] }
        return UserSettings.shared.getActiveDisplayTypes(usageData: nil, geminiUsageData: gemini)
            .filter { $0.provider == .gemini }
    }

    private func activeTypeCount(for provider: ProviderType) -> Int {
        switch provider {
        case .claude: return activeDisplayTypes.count
        case .codex: return activeCodexDisplayTypes.count
        case .gemini: return activeGeminiDisplayTypes.count
        }
    }

    private func hasData(for provider: ProviderType) -> Bool {
        switch provider {
        case .claude: return usageData != nil
        case .codex: return codexUsageData != nil
        case .gemini: return geminiUsageData != nil
        }
    }

    /// Limit rows a column shows. A single limit shows two info rows; a missing column
    /// reserves two rows for its loading/error state in the multi-column layout.
    private func rowCount(for provider: ProviderType, inMultiColumn: Bool) -> Int {
        let count = activeTypeCount(for: provider)
        let present = hasData(for: provider)
        if inMultiColumn {
            guard present else { return 2 }
            if provider == .claude { return count == 1 ? 2 : max(count, 1) }
            return max(count, 1)
        }
        if count == 1 { return 2 }
        if provider == .claude { return count }
        return max(count, present ? 1 : 0)
    }

    private func height(forRows rowCount: Int) -> CGFloat {
        // Base: ring, title, margins. Each row ≈ 26pt with 5pt spacing.
        let rowHeight: CGFloat = 26
        let spacing: CGFloat = 5
        return 190 + CGFloat(rowCount) * rowHeight + CGFloat(max(0, rowCount - 1)) * spacing
    }

    private var multiProviderHeight: CGFloat {
        let maxRows = visibleProviders.map { rowCount(for: $0, inMultiColumn: true) }.max() ?? 2
        return height(forRows: maxRows)
    }

    private var contentSpacing: CGFloat {
        let visibleTypeCount = activeTypeCount(for: visibleProviders.first ?? .claude)
        return visibleTypeCount >= 2 ? 10 : 16
    }

    private var multiProviderDividerHeight: CGFloat {
        max(35, multiProviderHeight - 28)
    }

    private static let columnWidth: CGFloat = 290

    private var contentWidth: CGFloat {
        Self.columnWidth * CGFloat(visibleProviders.count)
    }

    private var contentHeight: CGFloat {
        if isMultiProviderActive {
            return multiProviderHeight
        }
        return height(forRows: rowCount(for: visibleProviders.first ?? .claude, inMultiColumn: false))
    }

    /// 标题旁小叹号要说明的错误；nil 表示不显示
    /// 有缓存数据时的瞬时错误（限流/网络）不清空界面，只提示；认证类错误和无数据时走全屏错误页
    private func staleDataWarning(for provider: ProviderType) -> String? {
        switch provider {
        case .claude:
            guard usageData != nil, !errorRequiresAuthAction else { return nil }
            return errorMessage
        case .codex:
            guard codexUsageData != nil, !codexErrorRequiresAuthAction, !codexNeedsRelogin else { return nil }
            return codexErrorMessage
        case .gemini:
            guard geminiUsageData != nil, !geminiErrorRequiresAuthAction else { return nil }
            return geminiErrorMessage
        }
    }

    @ViewBuilder
    private var claudeMainContent: some View {
        if let error = errorMessage, usageData == nil || errorRequiresAuthAction {
            // 错误信息（无缓存数据或认证类错误时才全屏展示）
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.orange)
                Text(error)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)

                // 操作按钮组
                HStack(spacing: 12) {
                    if data.needsSignIn.contains(.claude) {
                        // Signed in before but rejected now: go straight to the browser sign-in
                        Button(action: { onMenuAction?(.claudeRelogin) }) {
                            Label(L.Usage.signInAgain, systemImage: "arrow.counterclockwise.circle.fill")
                                .padding(.horizontal, 20)
                                .padding(.vertical, 8)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    } else if errorRequiresAuthAction {
                        Button(action: {
                            onMenuAction?(.account(.claude))
                        }) {
                            Label(L.Usage.goToSettings, systemImage: "key.fill")
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        } else if let data = usageData {
            // 使用数据
            VStack(spacing: 15) {
                // 根据用户设置选择圆环图或节奏图
                Group {
                    switch UserSettings.shared.preferences(for: .claude).graph {
                    case .ring:
                        // 圆形进度条
                        ZStack {
                            let primaryLimitData = getPrimaryLimitData(data: data, activeTypes: activeDisplayTypes)

                            if let primary = primaryLimitData {
                                let primaryRingColor = colorForPrimaryByActiveTypes(data: data, activeTypes: activeDisplayTypes)
                                let primaryRingRange = UsageRingDisplay.displayedTrimRange(
                                    usedPercentage: primary.percentage,
                                    showRemainingMode: showRemainingMode
                                )

                                Circle()
                                    .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                                    .frame(width: 100, height: 100)

                                if isClaudeRefreshing {
                                    loadingAnimation()
                                } else {
                                    UsageRingArc(primaryRingRange)
                                        .stroke(
                                            primaryRingColor,
                                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                                        )
                                        .frame(width: 100, height: 100)
                                        .rotationEffect(.degrees(-90))
                                        .animation(
                                            UsageRingDisplay.toggleAnimation,
                                            value: primaryRingRange
                                        )
                                }

                                if activeDisplayTypes.contains(.fiveHour) &&
                                   activeDisplayTypes.contains(.sevenDay) {
                                    let sevenDayPercentage = data.sevenDay?.percentage

                                    if let percentage = sevenDayPercentage {
                                        let outerRingRange = UsageRingDisplay.displayedTrimRange(
                                            usedPercentage: percentage,
                                            showRemainingMode: showRemainingMode
                                        )

                                        Circle()
                                            .stroke(Color.gray.opacity(0.15), lineWidth: 3)
                                            .frame(width: 114, height: 114)

                                        if isClaudeRefreshing {
                                            outerLoadingAnimation()
                                        } else {
                                            UsageRingArc(outerRingRange)
                                                .stroke(
                                                    colorForSevenDay(percentage),
                                                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                                                )
                                                .frame(width: 114, height: 114)
                                                .rotationEffect(.degrees(-90))
                                                .animation(
                                                    UsageRingDisplay.toggleAnimation,
                                                    value: outerRingRange
                                                )
                                        }
                                    }
                                }

                                DetailUsageRingCenterText(
                                    usedPercentage: primary.percentage,
                                    showRemainingMode: showRemainingMode
                                )
                            }
                        }
                        .contentShape(Circle())
                    case .pace:
                        PaceGraphView(
                            usageData: data,
                            activeDisplayTypes: activeDisplayTypes,
                            isRefreshing: isClaudeRefreshing,
                            showRemainingMode: showRemainingMode
                        )
                        .contentShape(Rectangle())
                    }
                }
                .frame(height: 114)
                .onTapGesture {
                    if refreshState.canRefresh && !refreshState.isRefreshing {
                        onMenuAction?(.refreshClaude)
                    }
                }
                .onLongPressGesture(minimumDuration: 3.0) {
                    // 长按圆环切换动画类型（仅圆环图有效）
                    guard UserSettings.shared.preferences(for: .claude).graph == .ring else { return }
                    let allTypes = LoadingAnimationType.allCases
                    let currentIndex = allTypes.firstIndex(of: claudeAnimationType) ?? 0
                    let nextIndex = (currentIndex + 1) % allTypes.count
                    claudeAnimationType = allTypes[nextIndex]

                    showAnimationHint(claudeAnimationType.name, provider: .claude)
                }

                VStack(spacing: 8) {
                    let activeTypes = activeDisplayTypes

                    if activeTypes.count >= 2 {
                        VStack(spacing: 5) {
                            ForEach(activeTypes, id: \.self) { type in
                                UnifiedLimitRow(
                                    type: type,
                                    data: data,
                                    showRemainingMode: showRemainingMode
                                )
                            }
                            // The first two models use the slots above; any further ones (e.g. Fable +
                            // Opus + Sonnet) follow in Claude's order, alternating the two shapes and
                            // labeled with the model name Claude reports. Shown with either slot.
                            if activeDisplayTypes.contains(.opusWeekly) || activeDisplayTypes.contains(.sonnetWeekly) {
                                let overflow = Array(data.weeklyModels.enumerated()).dropFirst(2)
                                ForEach(overflow, id: \.offset) { entry in
                                    UnifiedLimitRow(
                                        type: entry.offset % 2 == 0 ? .opusWeekly : .sonnetWeekly,
                                        data: data,
                                        showRemainingMode: showRemainingMode,
                                        weeklyModelOverride: entry.element
                                    )
                                }
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            toggleRemainingMode(.claude)
                        }
                    } else if activeTypes.count == 1 {
                        let singleType = activeTypes.first!

                        if singleType == .fiveHour, let fiveHour = data.fiveHour {
                            VStack(spacing: 5) {
                                InfoRow(
                                    icon: "clock.fill",
                                    title: L.Usage.fiveHourLimit,
                                    value: fiveHour.formattedResetsInHours
                                )
                                InfoRow(
                                    icon: "arrow.clockwise",
                                    title: L.Usage.resetTime,
                                    value: fiveHour.formattedResetTimeShort
                                )
                            }
                        } else if singleType == .sevenDay, let sevenDay = data.sevenDay {
                            VStack(spacing: 5) {
                                InfoRow(
                                    icon: "calendar",
                                    title: L.Usage.sevenDayLimit,
                                    value: sevenDay.formattedResetsInDays,
                                    tintColor: UsageColorScheme.paletteColorSwiftUI(.sevenDay, percentage: 0, opacity: 1) ?? .purple
                                )
                                InfoRow(
                                    icon: "calendar.badge.clock",
                                    title: L.Usage.resetDate,
                                    value: sevenDay.formattedResetDateLong,
                                    tintColor: UsageColorScheme.paletteColorSwiftUI(.sevenDay, percentage: 0, opacity: 1) ?? .purple
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
            }
        } else {
            // 加载中
            VStack(spacing: 12) {
                ProgressView()
                    .scaleEffect(1.2)
                Text(L.Usage.loading)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(height: 100)
        }
    }

    /// 瞬时错误（如 429 限流）提示：标题旁的小叹号，点击后弹出说明
    /// - Note: 此前是内容区顶部的横幅，出现和消失都会改变弹窗高度（双栏时另一侧也跟着撑开）；
    ///   放进固定高度的标题行，弹窗尺寸不再跳动。说明用系统 popover 而不是 tooltip（.help）：
    ///   tooltip 只能悬停触发，且实测在这个弹窗里不出现
    private func staleDataIndicator(_ error: String, provider: ProviderType) -> some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 12))
            .foregroundColor(.orange)
            .contentShape(Rectangle())
            .onTapGesture { toggleStaleDataDetail(for: provider) }
            .accessibilityLabel(error)
            .popover(
                isPresented: Binding(
                    get: { staleDataDetailProvider == provider },
                    set: { isPresented in
                        if !isPresented, staleDataDetailProvider == provider {
                            staleDataDetailProvider = nil
                        }
                    }
                ),
                arrowEdge: .bottom
            ) {
                staleDataDetail(error, provider: provider)
            }
    }

    /// 小叹号弹出的说明：错误原因 + 界面上的数据是几点拿到的
    private func staleDataDetail(_ error: String, provider: ProviderType) -> some View {
        let lines = [
            error,
            [L.Error.showingCachedData, lastFetchedTimeText(for: provider)].compactMap { $0 }.joined(separator: " ")
        ]
        return VStack(alignment: .leading, spacing: 4) {
            Text(lines[0])
            Text(lines[1])
                .foregroundColor(.secondary)
        }
        .font(.system(size: DetailPopoverText.fontSize))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: DetailPopoverText.width(fitting: lines, maxWidth: 260), alignment: .leading)
        .padding(12)
    }

    // MARK: - Header Buttons

    /// Refresh and Settings buttons (shared by the single- and multi-column headers)
    @ViewBuilder
    private var refreshAndMenuButtons: some View {
        Button(action: { onMenuAction?(.refresh) }) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .opacity(refreshState.canRefresh ? 1.0 : 0.3)
                .spinning(active: refreshState.isRefreshing)
                .frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .disabled(!refreshState.canRefresh || refreshState.isRefreshing)
        .focusable(false)

        Button(action: { onMenuAction?(updater.hasPendingUpdate ? .about : .settings) }) {
            Image(systemName: "gearshape")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .frame(width: 20, height: 20)
                .overlay(alignment: .topTrailing) {
                    if updater.hasPendingUpdate {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 7, height: 7)
                            .offset(x: 1, y: -1)
                    }
                }
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(updater.hasPendingUpdate ? "Update available" : "Settings")
    }

    @ViewBuilder
    private func headerView(provider: ProviderType, showsControls: Bool) -> some View {
        let headerIconSize: CGFloat = 18
        let headerRowHeight: CGFloat = 20
        HStack {
            Image(nsImage: ImageHelper.providerMark(provider, size: headerIconSize))
                .resizable()
                .frame(width: headerIconSize, height: headerIconSize)

            // 标题与其后的状态标记视觉上是一组，间距收紧到 4pt，给重置预告的文字留出宽度
            HStack(spacing: 4) {
                Text(title(for: provider))
                    .font(.headline)
                    // 标题优先完整显示，挤不下时由重置预告的文字缩小让位
                    .layoutPriority(1)

                if let error = staleDataWarning(for: provider) {
                    staleDataIndicator(error, provider: provider)
                }
            }
            // 高于 Spacer：放得下时整组不被 Spacer 分走宽度
            .layoutPriority(1)

            // 最小宽度为 0：与刷新按钮之间仍有 HStack 默认间距，最挤时把这 4pt 也让给文字
            Spacer(minLength: 0)

            if showsControls {
                refreshAndMenuButtons
            }
        }
        .frame(height: headerRowHeight, alignment: .center)
        .padding(.horizontal)
        .padding(.top)
    }

    @ViewBuilder
    private func codexOnlyMainContent(codex: CodexUsageData?) -> some View {
        if let codex {
            CodexColumnView(
                codexUsageData: codex,
                showRemainingMode: remainingBinding(.codex),
                refreshState: refreshState,
                animationType: $codexAnimationType,
                onRefresh: { onMenuAction?(.refreshCodex) },
                onAnimationHint: { showAnimationHint($0, provider: .codex) },
                onToggleRemainingMode: { toggleRemainingMode(.codex) }
            )
        } else if let error = codexErrorMessage {
            VStack(spacing: 12) {
                Image(systemName: codexNeedsRelogin ? "lock.open.trianglebadge.exclamationmark.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.orange)
                Text(error)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)

                if codexNeedsRelogin {
                    // 三级刷新均失败：提供一键重新登录入口
                    Button(action: {
                        onMenuAction?(.codexRelogin)
                    }) {
                        Label(L.Usage.signInAgain, systemImage: "arrow.counterclockwise.circle.fill")
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                } else {
                    HStack(spacing: 12) {
                        // 与 Claude 一致：只有认证类错误才引导去设置，网络/限流错误去改凭据无济于事
                        if codexErrorRequiresAuthAction {
                            Button(action: {
                                onMenuAction?(.account(.codex))
                            }) {
                                Label(L.Usage.goToSettings, systemImage: "key.fill")
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
        } else {
            VStack(spacing: 12) {
                ProgressView()
                    .scaleEffect(1.2)
                Text(L.Usage.loading)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(height: 100)
        }
    }

    private func title(for provider: ProviderType) -> String {
        switch provider {
        case .claude: return L.Usage.title
        case .codex: return L.Usage.codexTitle
        case .gemini: return L.Usage.geminiTitle
        }
    }

    @ViewBuilder
    private func mainContent(for provider: ProviderType) -> some View {
        switch provider {
        case .claude: claudeMainContent
        case .codex: codexOnlyMainContent(codex: codexUsageData)
        case .gemini: geminiMainContent
        }
    }

    @ViewBuilder
    private var geminiMainContent: some View {
        if let gemini = geminiUsageData {
            GeminiColumnView(
                geminiUsageData: gemini,
                showRemainingMode: remainingBinding(.gemini),
                refreshState: refreshState,
                animationType: $geminiAnimationType,
                onRefresh: { onMenuAction?(.refreshGemini) },
                onAnimationHint: { showAnimationHint($0, provider: .gemini) },
                onToggleRemainingMode: { toggleRemainingMode(.gemini) }
            )
        } else if let error = geminiErrorMessage {
            VStack(spacing: 12) {
                Image(systemName: geminiErrorRequiresAuthAction ? "lock.open.trianglebadge.exclamationmark.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.orange)
                Text(error)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)

                if geminiErrorRequiresAuthAction {
                    Button(action: { onMenuAction?(.geminiRelogin) }) {
                        Label(L.Usage.geminiRelogin, systemImage: "arrow.up.forward.app.fill")
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        } else {
            VStack(spacing: 12) {
                ProgressView()
                    .scaleEffect(1.2)
                Text(L.Usage.loading)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(height: 100)
        }
    }

    private func singleColumnBody(_ provider: ProviderType) -> some View {
        VStack(spacing: contentSpacing) {
            VStack(spacing: contentSpacing) {
                headerView(provider: provider, showsControls: true)
                mainContent(for: provider)
            }
            .offset(y: isAnimationHintVisible(for: provider) ? -18 : 0)

            animationHintView(for: provider)
            Spacer()
        }
    }

    private var multiProviderBody: some View {
        let providers = visibleProviders
        return VStack(spacing: contentSpacing) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(providers, id: \.self) { provider in
                    VStack(spacing: contentSpacing) {
                        ZStack(alignment: .bottom) {
                            VStack(spacing: contentSpacing) {
                                // Refresh and menu controls sit on the rightmost column
                                headerView(provider: provider, showsControls: provider == providers.last)
                                mainContent(for: provider)
                            }
                            .offset(y: isAnimationHintVisible(for: provider) ? -18 : 0)
                        }
                        .overlay(alignment: .bottom) {
                            animationHintOverlay(for: provider)
                        }
                    }
                    .frame(width: Self.columnWidth, alignment: .top)
                }
            }
            .overlay(alignment: .leading) {
                ZStack(alignment: .leading) {
                    ForEach(1..<max(providers.count, 1), id: \.self) { index in
                        ProviderDivider(height: multiProviderDividerHeight)
                            .offset(x: Self.columnWidth * CGFloat(index))
                    }
                }
                .allowsHitTesting(false)
            }

            Spacer()
        }
    }

    private func isAnimationHintVisible(for provider: ProviderType) -> Bool {
        showAnimationTypeHint && animationTypeHintProvider == provider
    }

    @ViewBuilder
    private func animationHintView(for provider: ProviderType) -> some View {
        if isAnimationHintVisible(for: provider) {
            animationHintContent
                .transition(.opacity.combined(with: .scale))
        }
    }

    @ViewBuilder
    private func animationHintOverlay(for provider: ProviderType) -> some View {
        if isAnimationHintVisible(for: provider) {
            animationHintContent
                .offset(y: contentSpacing + 2)
                .transition(.opacity.combined(with: .scale))
        }
    }

    private var animationHintContent: some View {
        AnimationTypeHintView(animationTypeName: animationTypeHintName)
            .padding(.top, -8)
            .padding(.bottom, 6)
            .allowsHitTesting(false)
    }

    var body: some View {
        Group {
            if isMultiProviderActive {
                multiProviderBody
            } else {
                singleColumnBody(visibleProviders.first ?? .claude)
            }
        }
        .frame(width: contentWidth, height: contentHeight)
        .animation(.easeInOut(duration: 0.25), value: visibleProviders)
        .animation(.easeInOut(duration: 0.25), value: showAnimationTypeHint)
        .onAppear {
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                // 关闭期间菜单栏侧若有改动，重新打开时对齐回来
                remainingModes = UsageDetailView.storedRemainingModes()
            }
        }
        .onChange(of: staleDataDetailProvider) { provider in
            // 说明小弹窗收起：交给 MenuBarUI 判断是否点在了主界面之外
            if provider == nil {
                NotificationCenter.default.post(name: .detailPopoverDismissed, object: nil)
            }
        }
        .onDisappear {
            animationTypeHintDismissWorkItem?.cancel()
            animationTypeHintProvider = nil
            staleDataDetailProvider = nil
        }
    }

    private func showAnimationHint(_ animationTypeName: String, provider: ProviderType) {
        animationTypeHintDismissWorkItem?.cancel()
        animationTypeHintName = animationTypeName
        animationTypeHintProvider = provider

        withAnimation(.easeInOut(duration: 0.25)) {
            showAnimationTypeHint = true
        }

        let dismissWorkItem = DispatchWorkItem {
            withAnimation(.easeInOut(duration: 0.25)) {
                showAnimationTypeHint = false
                animationTypeHintProvider = nil
            }
        }
        animationTypeHintDismissWorkItem = dismissWorkItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: dismissWorkItem)
    }

    /// 界面上这份数据是什么时候拿到的：当天只显示时分，跨天带上日期
    private func lastFetchedTimeText(for provider: ProviderType) -> String? {
        guard let date = refreshState.lastSuccessAt[provider] else { return nil }
        return Calendar.current.isDateInToday(date)
            ? TimeFormatHelper.formatTimeOnly(date)
            : TimeFormatHelper.formatDateTime(date, dateTemplate: "MMMd")
    }

    /// 点小叹号：弹出或收起说明；点弹窗外任意处由系统自动收起
    private func toggleStaleDataDetail(for provider: ProviderType) {
        staleDataDetailProvider = staleDataDetailProvider == provider ? nil : provider
    }

    private func toggleRemainingMode(_ provider: ProviderType) {
        let next = !(remainingModes[provider] ?? false)
        withAnimation(UsageRingDisplay.toggleAnimation) {
            remainingModes[provider] = next
        }
        // Saved per provider; the didSet posts .remainingModeToggled, and MenuBarManager animates
        // that provider's menu bar icons along the same spring
        UserSettings.shared.updatePreferences(for: provider) { $0.showsRemaining = next }
    }
}
