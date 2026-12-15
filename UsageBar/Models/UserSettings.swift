//
//  UserSettings.swift
//  UsageBar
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

}

/// 菜单栏图标样式模式
enum IconStyleMode: String, CaseIterable, Codable {
    /// 彩色通透（默认，彩色无背景）
    case colorTranslucent = "color_translucent"
    /// 彩色带背景
    case colorWithBackground = "color_with_background"
    /// 单色（Template模式，跟随系统主题）
    case monochrome = "monochrome"

}

/// Everything set per provider: its menu bar icons, its popover column, and its colors.
/// Each provider has its own, so Claude can be colored while Codex is monochrome, or graph pace while Gemini shows rings.
struct ProviderPreferences: Codable, Equatable {
    // Menu bar
    var style: IconStyleMode = .colorTranslucent
    var content: IconDisplayMode = .percentageOnly
    /// The number in the middle of each separate metric icon. Merged rings never draw one
    var showsPercentage = true
    /// Whether the 5-hour and weekly rings merge into one icon. Only matters while both show
    var ringLayout: RingLayout = .separate

    // Popover
    var graph: GraphDisplayType = .ring
    /// Pace graph: weekly windows count weekdays only
    var paceWeekdaysOnly = false
    /// Fill rings with what's left instead of what's used, in the popover and the menu bar alike
    var showsRemaining = false
    /// List limits in the popover even when they're hidden from the menu bar
    var popoverShowsAllLimits = false

    // Colors
    var palette: LimitPalette = .brand
    /// Custom base colors as `#RRGGBB`, keyed by `LimitType` raw value. Missing limits use their brand color
    var customColors: [String: String] = [:]

    init() {}

    /// Missing keys fall back to the defaults, so fields added later don't wipe saved preferences
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ProviderPreferences()
        style = try container.decodeIfPresent(IconStyleMode.self, forKey: .style) ?? defaults.style
        content = try container.decodeIfPresent(IconDisplayMode.self, forKey: .content) ?? defaults.content
        showsPercentage = try container.decodeIfPresent(Bool.self, forKey: .showsPercentage) ?? defaults.showsPercentage
        ringLayout = try container.decodeIfPresent(RingLayout.self, forKey: .ringLayout) ?? defaults.ringLayout
        graph = try container.decodeIfPresent(GraphDisplayType.self, forKey: .graph) ?? defaults.graph
        paceWeekdaysOnly = try container.decodeIfPresent(Bool.self, forKey: .paceWeekdaysOnly) ?? defaults.paceWeekdaysOnly
        showsRemaining = try container.decodeIfPresent(Bool.self, forKey: .showsRemaining) ?? defaults.showsRemaining
        popoverShowsAllLimits = try container.decodeIfPresent(Bool.self, forKey: .popoverShowsAllLimits) ?? defaults.popoverShowsAllLimits
        palette = try container.decodeIfPresent(LimitPalette.self, forKey: .palette) ?? defaults.palette
        customColors = try container.decodeIfPresent([String: String].self, forKey: .customColors) ?? defaults.customColors
    }
}

// MARK: - Refresh Modes

/// 刷新模式
enum RefreshMode: String, CaseIterable, Codable {
    /// 智能频率（根据使用情况自动调整）
    case smart = "smart"
    /// 固定频率（用户手动设置）
    case fixed = "fixed"
    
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
        #if DEBUG
        if DemoMode.isActive { return ProviderType.allCases }
        #endif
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

    /// Preferences per provider, stored as JSON keyed by provider raw value
    @Published private(set) var providerPreferences: [ProviderType: ProviderPreferences] {
        didSet {
            #if DEBUG
            // Demo mode shares the real app's defaults; its sample looks must never be saved
            if !DemoMode.isActive { Self.save(providerPreferences, to: defaults) }
            #else
            Self.save(providerPreferences, to: defaults)
            #endif
            // Flipping used/remaining animates the menu bar icon instead of redrawing it at once
            // (see MenuBarUI.animateRemainingModeTransition), so it gets its own notification
            for provider in ProviderType.allCases {
                let was = oldValue[provider]?.showsRemaining ?? false
                if preferences(for: provider).showsRemaining != was {
                    NotificationCenter.default.post(name: .remainingModeToggled, object: nil, userInfo: ["provider": provider])
                }
            }
            if Self.withoutRemaining(providerPreferences) != Self.withoutRemaining(oldValue) {
                NotificationCenter.default.post(name: .settingsChanged, object: nil)
            }
        }
    }

    private static let providerPreferencesKey = "providerPreferences"

    private static func save(_ preferences: [ProviderType: ProviderPreferences], to defaults: UserDefaults) {
        let byRawValue = Dictionary(uniqueKeysWithValues: preferences.map { ($0.key.rawValue, $0.value) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        if let encoded = try? encoder.encode(byRawValue) {
            defaults.set(encoded, forKey: providerPreferencesKey)
        }
    }

    private static func withoutRemaining(_ preferences: [ProviderType: ProviderPreferences]) -> [ProviderType: ProviderPreferences] {
        preferences.mapValues { var copy = $0; copy.showsRemaining = false; return copy }
    }

    func preferences(for provider: ProviderType) -> ProviderPreferences {
        providerPreferences[provider] ?? ProviderPreferences()
    }

    func setPreferences(_ preferences: ProviderPreferences, for provider: ProviderType) {
        guard preferences != self.preferences(for: provider) else { return }
        providerPreferences[provider] = preferences
    }

    /// Changes one provider's preferences in place
    func updatePreferences(for provider: ProviderType, _ change: (inout ProviderPreferences) -> Void) {
        var updated = preferences(for: provider)
        change(&updated)
        setPreferences(updated, for: provider)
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
    
    /// Limits the user switched off. Everything with data shows unless it is in here, so new
    /// providers and new limit types appear without any setup.
    @Published var hiddenLimitTypes: Set<LimitType> {
        didSet {
            defaults.set(hiddenLimitTypes.map(\.rawValue), forKey: "hiddenLimitTypes")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    func isLimitShown(_ type: LimitType) -> Bool { !hiddenLimitTypes.contains(type) }

    func setLimit(_ type: LimitType, shown: Bool) {
        if shown { hiddenLimitTypes.remove(type) } else { hiddenLimitTypes.insert(type) }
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

        // Menu bar and popover options used to be one setting for every provider; each provider starts
        // from them. "providerIconStyles" held the menu bar half in builds before the popover moved too.
        // Only what's actually saved: launch arguments (screenshots) show up in UserDefaults too,
        // and migrating those would overwrite the real preferences
        let persisted = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) } ?? [:]
        var preferences: [ProviderType: ProviderPreferences]
        if let data = defaults.data(forKey: Self.providerPreferencesKey) ?? defaults.data(forKey: "providerIconStyles"),
           let byRawValue = try? JSONDecoder().decode([String: ProviderPreferences].self, from: data) {
            preferences = Dictionary(uniqueKeysWithValues: byRawValue.compactMap { key, value in
                ProviderType(rawValue: key).map { ($0, value) }
            })
        } else {
            var legacy = ProviderPreferences()
            legacy.style = (persisted["iconStyleMode"] as? String).flatMap(IconStyleMode.init(rawValue:)) ?? legacy.style
            legacy.content = (persisted["iconDisplayMode"] as? String).flatMap(IconDisplayMode.init(rawValue:)) ?? legacy.content
            preferences = Dictionary(uniqueKeysWithValues: ProviderType.allCases.map { ($0, legacy) })
        }
        defaults.removeObject(forKey: "providerIconStyles")
        defaults.removeObject(forKey: "iconStyleMode")
        defaults.removeObject(forKey: "iconDisplayMode")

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
        
        // Visibility. Migrates the old smart/custom display mode: custom kept only the checked
        // limits, so everything else becomes hidden; "custom applies to menu bar only" meant the
        // popover listed everything.
        if let rawValues = defaults.array(forKey: "hiddenLimitTypes") as? [String] {
            self.hiddenLimitTypes = Set(rawValues.compactMap { LimitType(rawValue: $0) })
        } else {
            let wasCustom = defaults.string(forKey: "displayMode") == "custom"
            let checked = Set((defaults.array(forKey: "customDisplayTypes") as? [String] ?? []).compactMap { LimitType(rawValue: $0) })
            let hidden = wasCustom ? Set(LimitType.allCases).subtracting(checked) : []
            let showsAll = wasCustom && defaults.bool(forKey: "customDisplayMenuBarOnly")
            self.hiddenLimitTypes = hidden
            defaults.set(hidden.map(\.rawValue), forKey: "hiddenLimitTypes")
            if showsAll {
                for provider in ProviderType.allCases { preferences[provider, default: ProviderPreferences()].popoverShowsAllLimits = true }
            }
            for key in ["displayMode", "customDisplayTypes", "customDisplayMenuBarOnly", "appearance", "timeFormatPreference"] {
                defaults.removeObject(forKey: key)
            }
        }

        // The popover's options were global until they moved into each provider's preferences
        let legacyPopover: [(key: String, apply: (inout ProviderPreferences) -> Void)] = [
            ("graphDisplayType", { $0.graph = (persisted["graphDisplayType"] as? String).flatMap(GraphDisplayType.init(rawValue:)) ?? .ring }),
            ("linearGraphWeekdaysOnly", { $0.paceWeekdaysOnly = persisted["linearGraphWeekdaysOnly"] as? Bool ?? false }),
            ("showRemainingMode", { $0.showsRemaining = persisted["showRemainingMode"] as? Bool ?? false }),
            ("popoverShowsAllLimits", { $0.popoverShowsAllLimits = persisted["popoverShowsAllLimits"] as? Bool ?? false }),
        ]
        for (key, apply) in legacyPopover where persisted[key] != nil {
            for provider in ProviderType.allCases {
                var updated = preferences[provider] ?? ProviderPreferences()
                apply(&updated)
                preferences[provider] = updated
            }
            defaults.removeObject(forKey: key)
        }
        Self.save(preferences, to: defaults)

        #if DEBUG
        // Screenshots (scripts/render-screenshots.sh) set every provider's look from the command line.
        // Applied before the first assignment below: once a @Published property holds a value, later
        // assignments run didSet even inside init, which would save these over the real preferences
        if DemoMode.isActive {
            let arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            for provider in ProviderType.allCases {
                var look = preferences[provider] ?? ProviderPreferences()
                if let raw = arguments["iconStyleMode"] as? String, let style = IconStyleMode(rawValue: raw) { look.style = style }
                if let raw = arguments["iconDisplayMode"] as? String, let content = IconDisplayMode(rawValue: raw) { look.content = content }
                if let raw = arguments["iconRingLayout"] as? String, let layout = RingLayout(rawValue: raw) { look.ringLayout = layout }
                if arguments["iconShowsPercentage"] != nil { look.showsPercentage = defaults.bool(forKey: "iconShowsPercentage") }
                if let raw = arguments["graphDisplayType"] as? String, let graph = GraphDisplayType(rawValue: raw) { look.graph = graph }
                if arguments["showRemainingMode"] != nil { look.showsRemaining = defaults.bool(forKey: "showRemainingMode") }
                if arguments["popoverShowsAllLimits"] != nil { look.popoverShowsAllLimits = defaults.bool(forKey: "popoverShowsAllLimits") }
                if let raw = arguments["iconPalette"] as? String, let palette = LimitPalette(rawValue: raw) { look.palette = palette }
                preferences[provider] = look
            }
        }
        #endif
        self.providerPreferences = preferences

        // 开机启动状态的加载已搬进 LaunchAtLoginManager.init()

        // 账户加载/迁移、开机启动注册状态、外观应用与系统主题监听都已分别搬进
        // AccountStore / LaunchAtLoginManager 各自的 init()；
        // 这里只需转发它们的 objectWillChange，让 @ObservedObject var settings =
        // UserSettings.shared 的 SwiftUI 视图在这些子对象变化时也能收到刷新。

        for publisher in [accountStore.objectWillChange, launchAtLoginManager.objectWillChange] {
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
        providerPreferences = [:]
        menuBarIconSize = .medium
        refreshMode = .smart
        refreshInterval = 180  // 固定模式默认3分钟
        hiddenLimitTypes = []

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
    @discardableResult
    func addAccount(_ account: Account) -> Account {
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
        accountStore.addCodexAccount(account).0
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
        accountStore.setGeminiAccount(account).0
    }

    func removeGeminiAccount(_ account: Account) {
        accountStore.removeGeminiAccount(account)
    }

    func updateGeminiAccount(_ account: Account, alias: String?) {
        accountStore.updateGeminiAccount(account, alias: alias)
    }

    // MARK: - Launch at Login Management
    // LaunchAtLoginManager does the work; called on launch, on becoming active and when General appears.

    /// 从系统读取实际的开机启动状态并更新UI
    func syncLaunchAtLoginStatus() {
        launchAtLoginManager.refreshStatus(force: false)
    }

    // MARK: - Display Logic

    /// Limits to draw, in display order: every limit with data that the user hasn't hidden.
    /// The popover ignores the hidden set for providers with `popoverShowsAllLimits` on.
    func getActiveDisplayTypes(usageData: UsageData?, codexUsageData: CodexUsageData? = nil, geminiUsageData: GeminiUsageData? = nil, forMenuBar: Bool = false) -> [LimitType] {
        let available = Self.availableLimitTypes(usageData: usageData, codexUsageData: codexUsageData, geminiUsageData: geminiUsageData)
        return available.filter { type in
            isLimitShown(type) || (!forMenuBar && preferences(for: type.provider).popoverShowsAllLimits)
        }
    }

    /// Every limit the providers currently report, in display order
    static func availableLimitTypes(usageData: UsageData?, codexUsageData: CodexUsageData?, geminiUsageData: GeminiUsageData?) -> [LimitType] {
        var types: [LimitType] = []
        if let data = usageData {
            // Every Claude plan has the 5-hour and weekly windows
            types += [.fiveHour, .sevenDay]
            if data.extraUsage?.enabled == true { types.append(.extraUsage) }
            if data.opus != nil { types.append(.opusWeekly) }
            if data.sonnet != nil { types.append(.sonnetWeekly) }
        }
        if let codex = codexUsageData {
            // Codex has dropped its 5-hour window before, so neither window is assumed
            if codex.primary != nil { types.append(.codexPrimary) }
            if codex.secondary != nil { types.append(.codexSecondary) }
            if codex.extraUsage?.enabled == true { types.append(.codexExtraUsage) }
        }
        if let gemini = geminiUsageData {
            if gemini.fiveHour != nil { types.append(.geminiFiveHour) }
            if gemini.weekly != nil { types.append(.geminiWeekly) }
            // Antigravity's Claude/GPT pool only once it has been used, so it doesn't crowd the column
            if let used = gemini.thirdPartyFiveHour, used.percentage > 0 { types.append(.antigravityThirdPartyFiveHour) }
            if let used = gemini.thirdPartyWeekly, used.percentage > 0 { types.append(.antigravityThirdPartyWeekly) }
        }
        return types
    }

    /// Color needs at least one metric to tint; a provider with all its limits hidden falls back to monochrome
    func canUseColoredTheme(for provider: ProviderType, usageData: UsageData?, codexUsageData: CodexUsageData?, geminiUsageData: GeminiUsageData?) -> Bool {
        getActiveDisplayTypes(usageData: usageData, codexUsageData: codexUsageData, geminiUsageData: geminiUsageData, forMenuBar: true)
            .contains { $0.provider == provider }
    }

    /// The 5-hour/weekly pairs the merged ring layouts fold into one icon
    static let ringPairs: [(outer: LimitType, inner: LimitType)] = [
        (.fiveHour, .sevenDay),
        (.codexPrimary, .codexSecondary),
        (.geminiFiveHour, .geminiWeekly),
        (.antigravityThirdPartyFiveHour, .antigravityThirdPartyWeekly),
    ]
}

// MARK: - Notification Names

/// 设置相关通知名称扩展
// 注意：通知名称现已迁移到 NotificationNames.swift
// 保持向后兼容性的导入
