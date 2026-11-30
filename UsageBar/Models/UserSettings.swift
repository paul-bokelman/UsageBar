//
//  UserSettings.swift
//  UsageBar
//
//  Created by f-is-h on 2025-10-15.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import Foundation
import SwiftUI
import Combine
import ServiceManagement

// MARK: - Display Modes

/// 菜单栏图标显示模式
enum IconDisplayMode: String, CaseIterable, Codable {
    /// 仅显示百分比圆环
    case percentageOnly = "percentage_only"
    /// 仅显示应用图标
    case iconOnly = "icon_only"
    /// 同时显示图标和百分比
    case both = "both"
    /// 不显示图标（双 Provider 时显示尖头分隔线）
    case none = "no_display"

    var localizedName: String {
        switch self {
        case .percentageOnly:
            return L.Display.percentageOnly
        case .iconOnly:
            return L.Display.iconOnly
        case .both:
            return L.Display.both
        case .none:
            return L.Display.none
        }
    }
}

/// 菜单栏图标尺寸档位。
/// 菜单栏本身高 22pt（刘海机型更高），叠加显示器 DPI 与视力差异，不存在对所有人都合适的
/// 单一取值，因此交由用户选择。取值即绘制画布的边长，圆环与不规则图标共用。
enum MenuBarIconSize: String, CaseIterable, Codable {
    /// 紧凑（3.3.0 及之前的固定值）
    case small = "small"
    /// 标准（默认）
    case medium = "medium"
    /// 醒目——在非刘海机型上几乎贴满 22pt 菜单栏，上下无留白
    case large = "large"

    /// 图标绘制画布边长（pt）
    var pointSize: CGFloat {
        switch self {
        case .small: return 18
        case .medium: return 20
        case .large: return 22
        }
    }

    var localizedName: String {
        switch self {
        case .small: return L.IconSize.small
        case .medium: return L.IconSize.medium
        case .large: return L.IconSize.large
        }
    }
}

/// 菜单栏图标样式模式
enum IconStyleMode: String, CaseIterable, Codable {
    /// 彩色通透（默认，彩色无背景）
    case colorTranslucent = "color_translucent"
    /// 彩色带背景
    case colorWithBackground = "color_with_background"
    /// 单色（Template模式，跟随系统主题）
    case monochrome = "monochrome"
    
    var localizedName: String {
        switch self {
        case .colorTranslucent:
            return L.IconStyle.colorTranslucent
        case .colorWithBackground:
            return L.IconStyle.colorWithBackground
        case .monochrome:
            return L.IconStyle.monochrome
        }
    }
    
    var description: String {
        switch self {
        case .colorTranslucent:
            return L.IconStyle.colorTranslucentDesc
        case .colorWithBackground:
            return L.IconStyle.colorWithBackgroundDesc
        case .monochrome:
            return L.IconStyle.monochromeDesc
        }
    }
}

// MARK: - Refresh Modes

/// 刷新模式
enum RefreshMode: String, CaseIterable, Codable {
    /// 智能频率（根据使用情况自动调整）
    case smart = "smart"
    /// 固定频率（用户手动设置）
    case fixed = "fixed"
    
    var localizedName: String {
        switch self {
        case .smart:
            return L.Refresh.smartMode
        case .fixed:
            return L.Refresh.fixedMode
        }
    }
}

/// 数据刷新频率
enum RefreshInterval: Int, CaseIterable, Codable {
    /// 1分钟刷新一次
    case oneMinute = 60
    /// 3分钟刷新一次
    case threeMinutes = 180
    /// 5分钟刷新一次
    case fiveMinutes = 300
    /// 10分钟刷新一次
    case tenMinutes = 600
    
    var localizedName: String {
        switch self {
        case .oneMinute:
            return L.Refresh.oneMinute
        case .threeMinutes:
            return L.Refresh.threeMinutes
        case .fiveMinutes:
            return L.Refresh.fiveMinutes
        case .tenMinutes:
            return L.Refresh.tenMinutes
        }
    }
}

// MARK: - Limit Types

/// 限制类型
enum LimitType: String, CaseIterable, Codable {
    /// 5小时限制
    case fiveHour = "five_hour"
    /// 7天限制
    case sevenDay = "seven_day"
    /// Extra Usage 额外付费额度
    case extraUsage = "extra_usage"
    /// Opus 每周限制
    case opusWeekly = "seven_day_opus"
    /// Sonnet 每周限制
    case sonnetWeekly = "seven_day_sonnet"
    /// Codex 5小时窗口（primary）
    case codexPrimary = "codex_primary"
    /// Codex 7天窗口（secondary）
    case codexSecondary = "codex_secondary"
    /// Codex Extra Usage / credits
    case codexExtraUsage = "codex_extra_usage"
    /// Gemini models, 5-hour window (Antigravity quota)
    case geminiFiveHour = "gemini_five_hour"
    /// Gemini models, weekly window (Antigravity quota)
    case geminiWeekly = "gemini_weekly"
    /// Claude and GPT models inside Antigravity, 5-hour window
    case antigravityThirdPartyFiveHour = "antigravity_3p_five_hour"
    /// Claude and GPT models inside Antigravity, weekly window
    case antigravityThirdPartyWeekly = "antigravity_3p_weekly"

    /// 所属 Provider
    var provider: ProviderType {
        switch self {
        case .fiveHour, .sevenDay, .extraUsage, .opusWeekly, .sonnetWeekly:
            return .claude
        case .codexPrimary, .codexSecondary, .codexExtraUsage:
            return .codex
        case .geminiFiveHour, .geminiWeekly, .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly:
            return .gemini
        }
    }

    /// 是否为圆形图标（5小时、7天和 Codex 两项）
    var isCircular: Bool {
        return self == .fiveHour || self == .sevenDay || self == .codexPrimary || self == .codexSecondary
            || self == .geminiFiveHour || self == .geminiWeekly
            || self == .antigravityThirdPartyFiveHour || self == .antigravityThirdPartyWeekly
    }

    /// 是否为矩形图标（Opus和Sonnet）
    var isRectangular: Bool {
        return self == .opusWeekly || self == .sonnetWeekly
    }

    /// 是否为六边形图标（Extra Usage）
    var isHexagonal: Bool {
        return self == .extraUsage || self == .codexExtraUsage
    }

    /// 是否使用虚线样式（7天类型）
    var usesDashedStyle: Bool {
        return self == .sevenDay || self == .codexSecondary || self == .geminiWeekly || self == .antigravityThirdPartyWeekly
    }

    /// 显示名称
    var displayName: String {
        switch self {
        case .fiveHour:
            return L.LimitTypes.fiveHour
        case .sevenDay:
            return L.LimitTypes.sevenDay
        case .opusWeekly:
            return L.LimitTypes.opusWeekly
        case .sonnetWeekly:
            return L.LimitTypes.sonnetWeekly
        case .extraUsage:
            return L.LimitTypes.extraUsage
        case .codexPrimary:
            return L.LimitTypes.codexPrimary
        case .codexSecondary:
            return L.LimitTypes.codexSecondary
        case .codexExtraUsage:
            return L.LimitTypes.codexExtraUsage
        case .geminiFiveHour:
            return L.LimitTypes.geminiFiveHour
        case .geminiWeekly:
            return L.LimitTypes.geminiWeekly
        case .antigravityThirdPartyFiveHour:
            return L.LimitTypes.antigravityThirdPartyFiveHour
        case .antigravityThirdPartyWeekly:
            return L.LimitTypes.antigravityThirdPartyWeekly
        }
    }
}

// MARK: - Display Mode

/// 显示模式（智能显示 vs 自定义显示）
enum DisplayMode: String, CaseIterable, Codable {
    /// 智能显示 - 自动显示有数据的限制类型
    case smart = "smart"
    /// 自定义显示 - 用户手动选择要显示的限制类型
    case custom = "custom"

    var localizedName: String {
        switch self {
        case .smart:
            return L.DisplayOptions.smartDisplay
        case .custom:
            return L.DisplayOptions.customDisplay
        }
    }
}

/// 时间格式偏好
enum TimeFormatPreference: String, CaseIterable, Codable {
    /// 跟随系统
    case system = "system"
    /// 12 小时制
    case twelveHour = "twelve_hour"
    /// 24 小时制
    case twentyFourHour = "twenty_four_hour"

    var localizedName: String {
        switch self {
        case .system:
            return L.TimeFormat.system
        case .twelveHour:
            return L.TimeFormat.twelveHour
        case .twentyFourHour:
            return L.TimeFormat.twentyFourHour
        }
    }
}

/// 应用外观模式
enum AppAppearance: String, CaseIterable, Codable {
    /// 跟随系统
    case system = "system"
    /// 浅色
    case light = "light"
    /// 深色
    case dark = "dark"

    var localizedName: String {
        switch self {
        case .system:
            return L.Appearance.system
        case .light:
            return L.Appearance.light
        case .dark:
            return L.Appearance.dark
        }
    }

    /// 对应的 SwiftUI ColorScheme（system 返回 nil，表示跟随系统）
    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

/// 图表显示类型（圆环 vs 节奏）
///
/// rawValue 沿用旧名 `"circular"` / `"linear"`：它存在 UserDefaults 里，
/// 改了会把所有人已经选好的样式重置掉
enum GraphDisplayType: String, CaseIterable, Codable {
    /// 圆环图 - 当前用量的百分比环
    case ring = "circular"
    /// 节奏图 - 把每项限额放到「已过时间」轴上，和匀速对角线比快慢。
    /// 它不做任何预测，只画此刻的位置；旧名「线性」描述的是形状，
    /// 容易被当成趋势图
    case pace = "linear"

    var localizedName: String {
        switch self {
        case .ring:
            return L.GraphType.ring
        case .pace:
            return L.GraphType.pace
        }
    }
}

// MARK: - User Settings

/// 用户设置管理类
/// 负责管理应用的所有用户配置，包括认证信息、显示设置、语言等
/// 敏感信息（Organization ID 和 Session Key）存储在 Keychain 中
/// 非敏感设置存储在 UserDefaults 中
class UserSettings: ObservableObject {
    // MARK: - Singleton

    /// 单例实例
    static let shared = UserSettings()

    /// customDisplayTypes 的默认值，init() 与 resetToDefaults() 共用，避免两处定义漂移不一致
    static let defaultCustomDisplayTypes: Set<LimitType> = [.fiveHour, .sevenDay]

    // MARK: - Properties

    private let defaults = UserDefaults.standard
    private let keychain = KeychainManager.shared

    /// Combine 订阅集合：转发 accountStore 的 objectWillChange，让绑定 UserSettings 的 SwiftUI 视图
    /// 在账户数据变化时也能收到更新（见 init() 中的订阅）
    private var cancellables = Set<AnyCancellable>()

    // MARK: - 多账户支持（v2.1.0，拆分到 AccountStore，见审计报告 4.1）

    /// 账户 CRUD、持久化、当前账户 ID 均已迁移到 AccountStore，这里只做门面转发，
    /// 保持外部调用点（settings.accounts、settings.addAccount(...) 等）零改动。
    let accountStore = AccountStore()

    var accounts: [Account] { accountStore.accounts }
    var currentAccountId: UUID? { accountStore.currentAccountId }
    var currentAccount: Account? { accountStore.currentAccount }

    var sessionKey: String {
        get { accountStore.sessionKey }
        set { accountStore.sessionKey = newValue }
    }

    // MARK: - Codex 账户支持

    var codexAccounts: [Account] { accountStore.codexAccounts }
    var currentCodexAccountId: UUID? { accountStore.currentCodexAccountId }
    var currentCodexAccount: Account? { accountStore.currentCodexAccount }
    var codexSessionToken: String { accountStore.codexSessionToken }
    var hasValidCodexCredentials: Bool { accountStore.hasValidCodexCredentials }

    // MARK: - Gemini account support

    var geminiAccounts: [Account] { accountStore.geminiAccounts }
    var currentGeminiAccountId: UUID? { accountStore.currentGeminiAccountId }
    var currentGeminiAccount: Account? { accountStore.currentGeminiAccount }
    var hasValidGeminiCredentials: Bool { accountStore.hasValidGeminiCredentials }

    /// Providers that are configured, in display order (Claude, Codex, Gemini).
    /// Drives the popover columns and the menu bar icon groups.
    var activeProviders: [ProviderType] {
        return ProviderType.allCases.filter { hasAccounts(for: $0) }
    }

    func hasAccounts(for provider: ProviderType) -> Bool {
        switch provider {
        case .claude: return !accounts.isEmpty
        case .codex: return !codexAccounts.isEmpty
        case .gemini: return !geminiAccounts.isEmpty
        }
    }

    /// Whether two or more providers are configured (multi-column popover, grouped menu bar icon).
    var isMultiProviderActive: Bool {
        activeProviders.count >= 2
    }

    // MARK: - 非敏感设置（存储在UserDefaults中）

    /// 菜单栏图标显示模式
    @Published var iconDisplayMode: IconDisplayMode {
        didSet {
            defaults.set(iconDisplayMode.rawValue, forKey: "iconDisplayMode")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }
    
    /// 菜单栏图标样式模式
    @Published var iconStyleMode: IconStyleMode {
        didSet {
            defaults.set(iconStyleMode.rawValue, forKey: "iconStyleMode")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }
    
    /// 菜单栏图标尺寸档位
    @Published var menuBarIconSize: MenuBarIconSize {
        didSet {
            defaults.set(menuBarIconSize.rawValue, forKey: "menuBarIconSize")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 刷新模式（智能/固定）
    @Published var refreshMode: RefreshMode {
        didSet {
            defaults.set(refreshMode.rawValue, forKey: "refreshMode")
            NotificationCenter.default.post(name: .refreshIntervalChanged, object: nil)
        }
    }
    
    /// 数据刷新间隔（秒）- 仅在固定模式下使用
    @Published var refreshInterval: Int {
        didSet {
            defaults.set(refreshInterval, forKey: "refreshInterval")
            NotificationCenter.default.post(name: .refreshIntervalChanged, object: nil)
        }
    }
    
    /// 外观模式的持久化、应用到 NSApp、系统主题监听都在 AppearanceManager 里，这里只做门面转发。
    /// 计算属性也能形成 ReferenceWritableKeyPath，$settings.appearance 双向绑定不受影响。
    let appearanceManager = AppearanceManager()

    var appearance: AppAppearance {
        get { appearanceManager.appearance }
        set { appearanceManager.appearance = newValue }
    }

    /// 时间格式偏好
    @Published var timeFormatPreference: TimeFormatPreference {
        didSet {
            defaults.set(timeFormatPreference.rawValue, forKey: "timeFormatPreference")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 显示模式（智能显示/自定义显示）
    @Published var displayMode: DisplayMode {
        didSet {
            defaults.set(displayMode.rawValue, forKey: "displayMode")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 进度显示口径：false = 已用量填充，true = 余量填充
    /// 由 Popover 点击切换（UsageDetailView.toggleRemainingMode），菜单栏图标跟着一起翻转，
    /// 两处口径必须一致，否则同一时刻菜单栏说 90 而主界面说 10。
    /// key 沿用 Popover 原来的 @AppStorage("showRemainingMode")，老用户的偏好直接继承。
    @Published var showRemainingMode: Bool {
        didSet {
            // 赋同值也会走 didSet（如 resetToDefaults 重置成已是的 false）。
            // 那时若照样发通知，菜单栏会播一段「从另一个口径切回来」的动画 ——
            // 图标先跳到反态再弹回，观感像闪了一下
            guard showRemainingMode != oldValue else { return }

            defaults.set(showRemainingMode, forKey: "showRemainingMode")
            // 专用通知而非 settingsChanged：后者会让菜单栏图标立即重画成终态，
            // 切换动画就没得播了（见 MenuBarUI.animateRemainingModeTransition）
            NotificationCenter.default.post(name: .remainingModeToggled, object: nil)
        }
    }

    /// 自定义显示的限制类型集合（仅在自定义模式下使用）
    @Published var customDisplayTypes: Set<LimitType> {
        didSet {
            let rawValues = customDisplayTypes.map { $0.rawValue }
            defaults.set(rawValues, forKey: "customDisplayTypes")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 图表显示类型（圆形/线性）
    @Published var graphDisplayType: GraphDisplayType {
        didSet {
            defaults.set(graphDisplayType.rawValue, forKey: "graphDisplayType")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 线性图的周限制时间轴是否只计工作日（周末不计入匀速节奏）
    @Published var paceGraphWeekdaysOnly: Bool {
        didSet {
            // UserDefaults 键沿用旧名，换键等于把大家的开关重置掉
            defaults.set(paceGraphWeekdaysOnly, forKey: "linearGraphWeekdaysOnly")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// 自定义显示是否仅应用于菜单栏（开启时 Popover 走智能显示）
    @Published var customDisplayMenuBarOnly: Bool {
        didSet {
            defaults.set(customDisplayMenuBarOnly, forKey: "customDisplayMenuBarOnly")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// Popover 端是否应该显示自定义模式的占位符（0% 空壳）
    /// 仅当显示模式为 custom 且未开启"仅应用于菜单栏"时为 true
    var shouldShowCustomPlaceholderInPopover: Bool {
        displayMode == .custom && !customDisplayMenuBarOnly
    }


    /// 开机启动的注册/注销/状态同步都在 LaunchAtLoginManager 里，这里只做门面转发。
    /// isEnabled 直接派生自 SMAppService.mainApp.status（唯一事实来源），
    /// 不再需要存储 Bool + 标志位防递归，失败时 Toggle 会随 status 不变而自动弹回。
    let launchAtLoginManager = LaunchAtLoginManager()

    var launchAtLogin: Bool {
        get { launchAtLoginManager.isEnabled }
        set { launchAtLoginManager.isEnabled = newValue }
    }

    /// 开机启动状态（用于UI显示）
    var launchAtLoginStatus: SMAppService.Status { launchAtLoginManager.status }

    // MARK: - 智能模式内部状态（不持久化，委托给 SmartRefreshPolicy 纯逻辑状态机）

    /// 智能刷新的 4 级监控模式状态机（纯逻辑，可独立单测，见 Helpers/SmartRefreshPolicy.swift）
    private let smartRefreshPolicy = SmartRefreshPolicy()

    /// 上次检测的百分比（用于检测变化）
    var lastUtilization: Double? {
        get { smartRefreshPolicy.lastUtilization }
        set { smartRefreshPolicy.lastUtilization = newValue }
    }

    /// 连续无变化次数
    var unchangedCount: Int {
        get { smartRefreshPolicy.unchangedCount }
        set { smartRefreshPolicy.unchangedCount = newValue }
    }

    /// 当前监控模式（智能模式下使用）
    var currentMonitoringMode: MonitoringMode {
        get { smartRefreshPolicy.currentMode }
        set { smartRefreshPolicy.currentMode = newValue }
    }

    // MARK: - Initialization
    
    /// 私有初始化方法（单例模式）
    /// 从 Keychain 加载敏感信息，从 UserDefaults 加载其他设置
    private init() {
        // MARK: - 从UserDefaults加载非敏感设置

        if let modeString = defaults.string(forKey: "iconDisplayMode"),
           let mode = IconDisplayMode(rawValue: modeString) {
            self.iconDisplayMode = mode
        } else {
            self.iconDisplayMode = .percentageOnly
        }
        
        if let styleString = defaults.string(forKey: "iconStyleMode"),
           let style = IconStyleMode(rawValue: styleString) {
            self.iconStyleMode = style
        } else {
            self.iconStyleMode = .colorTranslucent  // 默认彩色通透
        }
        
        if let sizeString = defaults.string(forKey: "menuBarIconSize"),
           let size = MenuBarIconSize(rawValue: sizeString) {
            self.menuBarIconSize = size
        } else {
            self.menuBarIconSize = .medium  // 默认标准尺寸
        }

        // 加载刷新模式，默认为智能模式
        if let modeString = defaults.string(forKey: "refreshMode"),
           let mode = RefreshMode(rawValue: modeString) {
            self.refreshMode = mode
        } else {
            self.refreshMode = .smart
        }
        
        let savedRefreshInterval = defaults.integer(forKey: "refreshInterval")
        self.refreshInterval = savedRefreshInterval > 0 ? savedRefreshInterval : 180 // 默认3分钟
        
        // 外观模式的加载已搬进 AppearanceManager.init()

        // 加载时间格式偏好，默认跟随系统
        if let timeFormatString = defaults.string(forKey: "timeFormatPreference"),
           let timeFormat = TimeFormatPreference(rawValue: timeFormatString) {
            self.timeFormatPreference = timeFormat
        } else {
            self.timeFormatPreference = .system
        }

        // 加载显示模式，默认为智能模式
        if let modeString = defaults.string(forKey: "displayMode"),
           let mode = DisplayMode(rawValue: modeString) {
            self.displayMode = mode
        } else {
            self.displayMode = .smart
        }

        // 进度显示口径，默认展示已用量（缺键时 bool(forKey:) 返回 false，正是所需默认值）
        self.showRemainingMode = defaults.bool(forKey: "showRemainingMode")

        // 加载自定义显示类型，默认为 5 小时和 7 天限制
        if let rawValues = defaults.array(forKey: "customDisplayTypes") as? [String] {
            self.customDisplayTypes = Set(rawValues.compactMap { LimitType(rawValue: $0) })
        } else {
            self.customDisplayTypes = Self.defaultCustomDisplayTypes
        }

        // 加载图表显示类型，默认为圆形
        if let typeString = defaults.string(forKey: "graphDisplayType"),
           let type = GraphDisplayType(rawValue: typeString) {
            self.graphDisplayType = type
        } else {
            self.graphDisplayType = .ring
        }

        // 线性图仅工作日，默认关闭（按自然时间计算）
        self.paceGraphWeekdaysOnly = defaults.bool(forKey: "linearGraphWeekdaysOnly")

        // 加载"自定义显示仅应用于菜单栏"开关，默认关闭（保持向后兼容）
        self.customDisplayMenuBarOnly = defaults.bool(forKey: "customDisplayMenuBarOnly")


        // 开机启动状态的加载已搬进 LaunchAtLoginManager.init()

        // 账户加载/迁移、开机启动注册状态、外观应用与系统主题监听都已分别搬进
        // AccountStore / LaunchAtLoginManager / AppearanceManager 各自的 init()；
        // 这里只需转发它们的 objectWillChange，让 @ObservedObject var settings =
        // UserSettings.shared 的 SwiftUI 视图在这些子对象变化时也能收到刷新。
        for publisher in [accountStore.objectWillChange, launchAtLoginManager.objectWillChange, appearanceManager.objectWillChange] {
            publisher
                .sink { [weak self] _ in self?.objectWillChange.send() }
                .store(in: &cancellables)
        }

        // 同步系统实际的开机启动状态（LaunchAtLoginManager.init 只读了一次快照，
        // 这里主动刷新一次以防应用启动前用户在系统设置里手动改过）
        syncLaunchAtLoginStatus()
    }
    
    // MARK: - Computed Properties

    /// Whether a Claude account is configured (Claude is OAuth-only: the credential is a refresh token)
    var hasValidCredentials: Bool {
        ClaudeAPIService.isOAuthRefreshToken(sessionKey)
    }

    /// 检查任一 Provider 的认证信息是否已配置
    var hasAnyValidCredentials: Bool {
        return hasValidCredentials || hasValidCodexCredentials || hasValidGeminiCredentials
    }

    /// 获取当前生效的刷新间隔（秒）
    /// - Returns: 智能模式返回当前监控模式的间隔，固定模式返回用户设置的间隔
    var effectiveRefreshInterval: Int {
        switch refreshMode {
        case .smart:
            return currentMonitoringMode.interval
        case .fixed:
            return refreshInterval
        }
    }
    
    // MARK: - Public Methods

    /// 重置为默认设置
    /// 只重置非敏感设置，不影响认证信息
    func resetToDefaults() {
        appearance = .system
        iconDisplayMode = .percentageOnly
        iconStyleMode = .colorTranslucent
        menuBarIconSize = .medium
        refreshMode = .smart
        refreshInterval = 180  // 固定模式默认3分钟
        timeFormatPreference = .system
        displayMode = .smart
        showRemainingMode = false
        customDisplayTypes = Self.defaultCustomDisplayTypes
        customDisplayMenuBarOnly = false
        graphDisplayType = .ring
        paceGraphWeekdaysOnly = false

        // 重置智能模式状态
        lastUtilization = nil
        unchangedCount = 0
        currentMonitoringMode = .active
    }
    

    /// 更新智能监控模式
    /// 任一 Provider 用量变化会切回活跃模式；全部无变化才累计静默次数。
    /// 状态机本身在 SmartRefreshPolicy 中（纯逻辑、可单测），这里只处理日志和通知这两个副作用。
    /// - Parameter providerUtilizations: 本轮成功获取的 Provider 用量百分比
    func updateSmartMonitoringMode(providerUtilizations: [ProviderType: Double]) {
        // 只在智能模式下工作
        guard refreshMode == .smart else { return }

        let previousMode = smartRefreshPolicy.currentMode
        let modeChanged = smartRefreshPolicy.update(providerUtilizations: providerUtilizations)

        if modeChanged {
            logModeTransition(from: previousMode, to: smartRefreshPolicy.currentMode)
            NotificationCenter.default.post(name: .refreshIntervalChanged, object: nil)
        }
    }

    /// 记录模式切换日志
    /// - Parameters:
    ///   - from: 原模式
    ///   - to: 新模式
    private func logModeTransition(from: MonitoringMode, to: MonitoringMode) {
        let modeNames: [MonitoringMode: String] = [
            .active: "活跃 (1分钟)",
            .idleShort: "短期静默 (3分钟)",
            .idleMedium: "中期静默 (5分钟)",
            .idleLong: "长期静默 (10分钟)"
        ]
        AppLog.event(.refresh, "Smart monitoring mode changed: \(modeNames[from] ?? "") -> \(modeNames[to] ?? "")")
    }


    // MARK: - Account Management (v2.1.0)
    // 实际存取/持久化都在 AccountStore（Models/AccountStore.swift），这里只是门面转发，
    // 保持外部调用点不变。addCodexAccount 额外处理"首次接入 Codex"的展示类型初始化，
    // 因为那部分要读 displayMode/customDisplayTypes，属于 UserSettings 自己的地盘。

    /// 添加新账户
    /// - Parameter account: 要添加的账户
    func addAccount(_ account: Account) {
        accountStore.addAccount(account)
    }

    /// 删除账户
    /// - Parameter account: 要删除的账户
    func removeAccount(_ account: Account) {
        accountStore.removeAccount(account)
    }

    /// 切换到指定账户
    /// - Parameter account: 要切换到的账户
    func switchToAccount(_ account: Account) {
        accountStore.switchToAccount(account)
    }

    /// 更新账户信息
    /// - Parameters:
    ///   - account: 要更新的账户
    ///   - alias: 新的别名（可选）
    func updateAccount(_ account: Account, alias: String?) {
        accountStore.updateAccount(account, alias: alias)
    }

    /// 当前账户的显示名称
    var currentAccountName: String? { accountStore.currentAccountName }

    // MARK: - Codex Account Management

    @discardableResult
    func addCodexAccount(_ account: Account) -> Account {
        let (stored, wasFirstCodexAccount) = accountStore.addCodexAccount(account)
        if wasFirstCodexAccount {
            ensureDefaultCodexDisplayTypesForCustomMode()
        }
        return stored
    }

    func removeCodexAccount(_ account: Account) {
        accountStore.removeCodexAccount(account)
    }

    func switchToCodexAccount(_ account: Account) {
        accountStore.switchToCodexAccount(account)
    }

    func updateCodexAccount(_ account: Account, alias: String?) {
        accountStore.updateCodexAccount(account, alias: alias)
    }

    /// 静默更新 Codex 账户的 session-token（不触发 accountChanged 通知）
    /// 用于自动续期场景——只更新持久化数据，不触发重新拉取循环
    /// - Parameter oldToken: 发起刷新时该账号持有的 token，用于反查账号，详见 AccountTokenRotation
    func silentlyUpdateCodexSessionToken(_ newToken: String, replacing oldToken: String) {
        accountStore.silentlyUpdateCodexSessionToken(newToken, replacing: oldToken)
    }

    /// 静默更新 Claude 账户的 session-token（不触发 accountChanged 通知）
    /// 用于 OAuth refresh_token 轮换场景——只更新持久化数据，不触发重新拉取循环
    /// - Parameter oldToken: 发起刷新时该账号持有的 token，用于反查账号，详见 AccountTokenRotation
    func silentlyUpdateClaudeSessionToken(_ newToken: String, replacing oldToken: String) {
        accountStore.silentlyUpdateClaudeSessionToken(newToken, replacing: oldToken)
    }

    // MARK: - Gemini Account Management

    @discardableResult
    func setGeminiAccount(_ account: Account) -> Account {
        let (stored, wasFirst) = accountStore.setGeminiAccount(account)
        if wasFirst {
            ensureDefaultGeminiDisplayTypesForCustomMode()
        }
        return stored
    }

    func removeGeminiAccount(_ account: Account) {
        accountStore.removeGeminiAccount(account)
    }

    func updateGeminiAccount(_ account: Account, alias: String?) {
        accountStore.updateGeminiAccount(account, alias: alias)
    }

    private func ensureDefaultGeminiDisplayTypesForCustomMode() {
        guard displayMode == .custom else { return }
        let geminiTypes: Set<LimitType> = [.geminiFiveHour, .geminiWeekly]
        guard customDisplayTypes.isDisjoint(with: geminiTypes) else { return }
        customDisplayTypes.formUnion(geminiTypes)
    }

    private func ensureDefaultCodexDisplayTypesForCustomMode() {
        guard displayMode == .custom else { return }
        let codexTypes: Set<LimitType> = [.codexPrimary, .codexSecondary, .codexExtraUsage]
        guard customDisplayTypes.isDisjoint(with: codexTypes) else { return }
        customDisplayTypes.formUnion([.codexPrimary, .codexSecondary])
    }

    // MARK: - Launch at Login Management
    // 注册/注销/状态同步都在 LaunchAtLoginManager 里，这里只保留一个转发方法，
    // 供 ClaudeUsageMonitorApp（didBecomeActive）和设置页（onAppear）调用。

    /// 从系统读取实际的开机启动状态并更新UI
    func syncLaunchAtLoginStatus() {
        launchAtLoginManager.refreshStatus(force: false)
    }

    // MARK: - Display Logic Helper Methods (v2.0)

    /// 获取当前应该显示的限制类型列表
    /// - Parameters:
    ///   - usageData: Claude 用量数据
    ///   - codexUsageData: Codex 用量数据（可选，有 Codex 账号时传入）
    ///   - forMenuBar: 是否用于菜单栏渲染。当 customDisplayMenuBarOnly 开启时，
    ///                 仅菜单栏走 custom 分支，Popover 自动 fallback 到 smart 分支
    /// - Returns: 要显示的限制类型数组，按显示顺序排列
    func getActiveDisplayTypes(usageData: UsageData?, codexUsageData: CodexUsageData? = nil, geminiUsageData: GeminiUsageData? = nil, forMenuBar: Bool = false) -> [LimitType] {
        // 当"仅应用于菜单栏"开启且当前是为 Popover 渲染时，强制走智能分支
        let effectiveMode: DisplayMode = {
            if displayMode == .custom && customDisplayMenuBarOnly && !forMenuBar {
                return .smart
            }
            return displayMode
        }()
        switch effectiveMode {
        case .smart:
            // 智能模式：显示所有有数据的类型
            var types: [LimitType] = []

            // Claude 类型：按规范顺序 fiveHour → sevenDay → extraUsage → opus → sonnet
            if let data = usageData {
                // 5小时和7天限制始终显示，因为所有账号均受这两项限制约束
                types.append(.fiveHour)
                types.append(.sevenDay)
                if data.extraUsage?.enabled == true {
                    types.append(.extraUsage)
                }
                if data.opus != nil {
                    types.append(.opusWeekly)
                }
                if data.sonnet != nil {
                    types.append(.sonnetWeekly)
                }
            }

            // Codex 类型：仅在对应窗口确有数据时追加
            // （Codex 曾临时取消5小时窗口，此时 API 只返回7天窗口，
            //  不能像 Claude 的 fiveHour/sevenDay 那样假定 primary 必然存在）
            if let codex = codexUsageData {
                if codex.primary != nil {
                    types.append(.codexPrimary)
                }
                if codex.secondary != nil {
                    types.append(.codexSecondary)
                }
                if codex.extraUsage?.enabled == true {
                    types.append(.codexExtraUsage)
                }
            }

            // Gemini: append each window only when Google returned it
            if let gemini = geminiUsageData {
                if gemini.fiveHour != nil {
                    types.append(.geminiFiveHour)
                }
                if gemini.weekly != nil {
                    types.append(.geminiWeekly)
                }
                // Antigravity's Claude/GPT pool only once it has been used, so it doesn't crowd the column
                if let used = gemini.thirdPartyFiveHour, used.percentage > 0 {
                    types.append(.antigravityThirdPartyFiveHour)
                }
                if let used = gemini.thirdPartyWeekly, used.percentage > 0 {
                    types.append(.antigravityThirdPartyWeekly)
                }
            }

            return types

        case .custom:
            // 自定义模式：按用户选择排序，无论数据是否存在都显示
            // Codex 类型仅在有 Codex 账号时纳入候选；Debug mock 模式例外
            var orderedTypes: [LimitType] = [.fiveHour, .sevenDay, .extraUsage, .opusWeekly, .sonnetWeekly]
            if !codexAccounts.isEmpty {
                orderedTypes.append(contentsOf: [.codexPrimary, .codexSecondary, .codexExtraUsage])
            }
            if !geminiAccounts.isEmpty {
                orderedTypes.append(contentsOf: [.geminiFiveHour, .geminiWeekly,
                                                 .antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly])
            }
            return orderedTypes.filter { customDisplayTypes.contains($0) }
        }
    }

    /// 判断当前配置是否可以使用彩色主题
    /// - Returns: true 表示可以使用彩色主题
    func canUseColoredTheme(usageData: UsageData?) -> Bool {
        let activeTypes = getActiveDisplayTypes(usageData: usageData)

        // 现在所有限制类型都支持彩色显示
        // 只要有图标就可以使用彩色主题
        return !activeTypes.isEmpty
    }
}

// MARK: - Notification Names

/// 设置相关通知名称扩展
// 注意：通知名称现已迁移到 NotificationNames.swift
// 保持向后兼容性的导入
