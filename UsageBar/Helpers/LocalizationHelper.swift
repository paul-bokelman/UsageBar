//
//  LocalizationHelper.swift
//  UsageBar
//
//  Created by f-is-h on 2025-10-15.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import Foundation

/// Typed accessors for Localizable.strings (English only).
enum L {
    
    // MARK: - Menu Items
    enum Menu {
        static var settings: String { localized("menu.settings") }
        static var accounts: String { localized("menu.accounts") }
        static var claudeStatus: String { localized("menu.claude_status") }
        static var codexStatus: String { localized("menu.codex_status") }
        static var quit: String { localized("menu.quit") }
        static var account: String { localized("menu.account") }
        static var accountPrefix: String { localized("menu.account_prefix") }
    }

    // MARK: - Account Management
    enum Account {
        static var listTitle: String { localized("account.list_title") }
        static var noAccounts: String { localized("account.no_accounts") }
        static var addAccount: String { localized("account.add_account") }
        static var currentAccount: String { localized("account.current_account") }
        static var alias: String { localized("account.alias") }
        static var clearAlias: String { localized("account.clear_alias") }
        static var organizationId: String { localized("account.organization_id") }
        static var copyOrgId: String { localized("account.copy_org_id") }
        static var deleteAccount: String { localized("account.delete_account") }
        static var deleteConfirmTitle: String { localized("account.delete_confirm_title") }
        static var deleteConfirmMessage: String { localized("account.delete_confirm_message") }
        static var delete: String { localized("account.delete") }
        static var cancel: String { localized("account.cancel") }
        static var claudeAccounts: String { localized("account.claude_accounts") }
        static var codexAccounts: String { localized("account.codex_accounts") }
        static var codexCurrentAccount: String { localized("account.codex_current_account") }
        static var geminiAccounts: String { localized("account.gemini_accounts") }
        static var addGeminiAccount: String { localized("account.add_gemini_account") }
        static var geminiCurrentAccount: String { localized("account.gemini_current_account") }
        static var geminiSessionNote: String { localized("account.gemini_session_note") }
        static var geminiConnectFailedTitle: String { localized("account.gemini_connect_failed_title") }
    }
    
    // MARK: - Usage Detail View
    enum Usage {
        static var title: String { localized("usage.title") }
        static var available: String { localized("usage.available") }
        static var loading: String { localized("usage.loading") }
        static var goToSettings: String { localized("usage.go_to_settings") }
        static var resetTime: String { localized("usage.reset_time") }
        static var used: String { localized("usage.used") }
        static var fiveHourLimit: String { localized("usage.five_hour_limit") }
        static var sevenDayLimit: String { localized("usage.seven_day_limit") }
        static var resetDate: String { localized("usage.reset_date") }
        static var codexTitle: String { localized("usage.codex_title") }
        static var codexRelogin: String { localized("usage.codex_relogin") }
        static var geminiTitle: String { localized("usage.gemini_title") }
        static var geminiRelogin: String { localized("usage.gemini_relogin") }
        static var geminiSignedOut: String { localized("gemini.error.signed_out") }
        static var geminiUnavailable: String { localized("gemini.error.unavailable") }
    }
    
    // MARK: - Settings Tabs
    enum SettingsTab {
        static var display: String { localized("settings.tab.display") }
        static var data: String { localized("settings.tab.data") }
        static var general: String { localized("settings.tab.general") }
        static var accounts: String { localized("settings.tab.accounts") }
    }
    
    // MARK: - Settings General
    enum SettingsGeneral {
        static var launchSection: String { localized("settings.general.launch_section") }
        static var launchAtLogin: String { localized("settings.general.launch_at_login") }
        static var launchHint: String { localized("settings.general.launch_hint") }
        static var displaySection: String { localized("settings.general.display_section") }
        static var menubarIcon: String { localized("settings.general.menubar_icon") }
        static var menubarHint: String { localized("settings.general.menubar_hint") }
        static var menubarTheme: String { localized("settings.general.menubar_theme") }
        static var menubarIconSize: String { localized("settings.general.menubar_icon_size") }
        static var displayContent: String { localized("settings.general.display_content") }
        static var refreshSection: String { localized("settings.general.refresh_section") }
        static var refreshInterval: String { localized("settings.general.refresh_interval") }
        static var refreshHintSmart: String { localized("settings.general.refresh_hint_smart") }
        static var refreshHintFixed: String { localized("settings.general.refresh_hint_fixed") }
        static var resetButton: String { localized("settings.general.reset_button") }
    }

    
    // MARK: - Settings Authentication
    enum SettingsAuth {
        static var sessionKeyLabel: String { localized("settings.auth.session_key_label") }
    }
    
    
    // MARK: - Welcome View
    enum Welcome {

        // v2.0.0 Welcome Flow
    }
    
    // MARK: - Update
    enum Update {
        // 更新提示：菜单栏徽章 / 彩虹文字 / 弹窗横幅
    }
    
    // MARK: - Icon Display Mode
    enum Display {
        static var percentageOnly: String { localized("display.percentage_only") }
        static var iconOnly: String { localized("display.icon_only") }
        static var both: String { localized("display.both") }
        static var none: String { localized("display.none") }
        static var showIcon: String { localized("display.show_icon") }
        static var showPercentage: String { localized("display.show_percentage") }
    }
    
    // MARK: - Icon Style Mode
    enum IconSize {
        static var small: String { localized("menu_bar_icon_size.small") }
        static var medium: String { localized("menu_bar_icon_size.medium") }
        static var large: String { localized("menu_bar_icon_size.large") }
    }

    enum IconStyle {
        static var colorTranslucent: String { localized("icon_style.color_translucent") }
        static var colorWithBackground: String { localized("icon_style.color_with_background") }
        static var monochrome: String { localized("icon_style.monochrome") }
        static var colorTranslucentDesc: String { localized("icon_style.color_translucent_desc") }
        static var colorWithBackgroundDesc: String { localized("icon_style.color_with_background_desc") }
        static var monochromeDesc: String { localized("icon_style.monochrome_desc") }
    }
    
    // MARK: - Refresh Interval
    enum Refresh {
        static var smartMode: String { localized("refresh.smart_mode") }
        static var fixedMode: String { localized("refresh.fixed_mode") }
        static var oneMinute: String { localized("refresh.1_minute") }
        static var threeMinutes: String { localized("refresh.3_minutes") }
        static var fiveMinutes: String { localized("refresh.5_minutes") }
        static var tenMinutes: String { localized("refresh.10_minutes") }
    }
    
    
    // MARK: - Window Titles
    enum Window {
        static var settingsTitle: String { localized("window.settings_title") }
    }

    // MARK: - Detail Rows
    enum DetailRow {
        static var fiveHour: String { localized("detail_row.five_hour_limit") }
        static var sevenDay: String { localized("detail_row.seven_day_limit") }
        static var opusWeekly: String { localized("detail_row.opus_weekly_limit") }
        static var sonnetWeekly: String { localized("detail_row.sonnet_weekly_limit") }
        static var extraUsage: String { localized("detail_row.extra_usage") }
        static var antigravityThirdPartyFiveHour: String { localized("detail_row.antigravity_3p_five_hour") }
        static var antigravityThirdPartyWeekly: String { localized("detail_row.antigravity_3p_weekly") }
        static var today: String { localized("usage_data.detail_today") }

        static func creditsBalance(_ balance: Double) -> String {
            return String(format: localized("extra_usage.detail_credits_balance"), displayCredits(balance))
        }

        static func creditsRemaining(_ balance: Double) -> String {
            return String(format: localized("extra_usage.detail_credits_remaining"), displayCredits(balance))
        }

        private static func displayCredits(_ balance: Double) -> Int {
            max(0, Int(balance.rounded(.down)))
        }
    }

    // MARK: - Usage Data Formatting
    enum UsageData {
        static var notStartedReset: String { localized("usage_data.not_started_reset") }
        static var resettingSoon: String { localized("usage_data.resetting_soon") }
        static func resetsInHours(_ hours: Int, _ minutes: Int) -> String {
            String(format: localized("usage_data.resets_in_hours"), hours, minutes)
        }
        static func resetsInMinutes(_ minutes: Int) -> String {
            String(format: localized("usage_data.resets_in_minutes"), minutes)
        }
        static func resetsInDays(_ days: Int, _ hours: Int) -> String {
            String(format: localized("usage_data.resets_in_days"), days, hours)
        }
        static var unknown: String { localized("usage_data.unknown") }
        static var today: String { localized("usage_data.today") }
        static var tomorrow: String { localized("usage_data.tomorrow") }

        // Compact remaining formats
        static var compactResettingSoon: String { localized("usage_data.compact_resetting_soon") }
        static func compactRemainingMinutes(_ minutes: Int) -> String {
            String(format: localized("usage_data.compact_remaining_minutes"), minutes)
        }
        static func compactRemainingHours(_ hours: Int, _ minutes: Int) -> String {
            String(format: localized("usage_data.compact_remaining_hours"), hours, minutes)
        }
        static func compactRemainingDays(_ days: Int, _ hours: Int) -> String {
            String(format: localized("usage_data.compact_remaining_days"), days, hours)
        }
        static func compactRemainingDaysWithMinutes(_ days: Int, _ hours: Int, _ minutes: Int) -> String {
            String(format: localized("usage_data.compact_remaining_days_with_minutes"), days, hours, minutes)
        }
    }
    
    // MARK: - Error Messages
    enum Error {
        static var invalidUrl: String { localized("error.invalid_url") }
        static var noData: String { localized("error.no_data") }
        static var sessionExpired: String { localized("error.session_expired") }
        static var cloudflareBlocked: String { localized("error.cloudflare_blocked") }
        static var noCredentials: String { localized("error.no_credentials") }
        static var networkFailed: String { localized("error.network_failed") }
        static var decodingFailed: String { localized("error.decoding_failed") }
        static var usageDashboardUnavailable: String { localized("error.usage_dashboard_unavailable") }
        static var unauthorized: String { localized("error.unauthorized") }
        static var rateLimited: String { localized("error.rate_limited") }
        static var showingCachedData: String { localized("error.showing_cached_data") }
    }

    // MARK: - Diagnostics
    enum Diagnostic {

        // Diagnosis messages

        // Suggestion messages

        // Log folder access
    }

    // MARK: - Limit Types (v2.0.0)
    enum LimitTypes {
        static var fiveHour: String { localized("five_hour_limit") }
        static var sevenDay: String { localized("seven_day_limit") }
        static var opusWeekly: String { localized("opus_weekly_limit") }
        static var sonnetWeekly: String { localized("sonnet_weekly_limit") }
        static var extraUsage: String { localized("extra_usage") }
        static var codexPrimary: String { localized("codex_primary_limit") }
        static var codexSecondary: String { localized("codex_secondary_limit") }
        static var codexExtraUsage: String { localized("codex_extra_usage") }
        static var geminiFiveHour: String { localized("gemini_five_hour_limit") }
        static var geminiWeekly: String { localized("gemini_weekly_limit") }
        static var antigravityThirdPartyFiveHour: String { localized("antigravity_3p_five_hour_limit") }
        static var antigravityThirdPartyWeekly: String { localized("antigravity_3p_weekly_limit") }
    }

    // MARK: - Display Options (v2.0.0)
    enum DisplayOptions {
        static var title: String { localized("display_options") }
        static var smartDisplay: String { localized("smart_display") }
        static var smartDisplayDescription: String { localized("smart_display_description") }
        static var customDisplay: String { localized("custom_display") }
        static var customDisplayDescription: String { localized("custom_display_description") }
        static var displayModeLabel: String { localized("display_mode_label") }
        static var selectLimitTypes: String { localized("select_limit_types") }
        static var circularIconConstraint: String { localized("circular_icon_constraint") }
        static var coloredThemeUnavailable: String { localized("colored_theme_unavailable") }
        static var menuBarOnlyToggle: String { localized("custom_display.menu_bar_only_toggle") }
        static var menuBarOnlyDescription: String { localized("custom_display.menu_bar_only_description") }
    }

    // MARK: - Launch at Login
    enum LaunchAtLogin {
        static var statusEnabled: String { localized("launch.status.enabled") }
        static var statusDisabled: String { localized("launch.status.disabled") }
        static var statusRequiresApproval: String { localized("launch.status.requires_approval") }
        static var errorTitle: String { localized("launch.error.title") }
        static var errorEnable: String { localized("launch.error.enable") }
        static var errorDisable: String { localized("launch.error.disable") }
    }

    // MARK: - Extra Usage
    enum ExtraUsage {
        static var notEnabled: String { localized("extra_usage.not_enabled") }
        static var unlimited: String { localized("extra_usage.unlimited") }
        static var limitReached: String { localized("extra_usage.limit_reached") }
        static func remainingAmount(_ remaining: Double, symbol: String = "$") -> String {
            String(format: localized("extra_usage.remaining_amount"), symbol, remaining)
        }
        static func creditsBalance(_ balance: Double) -> String {
            return String(format: localized("extra_usage.credits_balance"), displayCredits(balance))
        }
        static func creditsRemaining(_ balance: Double) -> String {
            return String(format: localized("extra_usage.credits_remaining"), displayCredits(balance))
        }

        private static func displayCredits(_ balance: Double) -> Int {
            max(0, Int(balance.rounded(.down)))
        }
    }

    // MARK: - Loading Animation
    enum LoadingAnimation {
        static var rainbow: String { localized("loading_animation.rainbow") }
        static var dashed: String { localized("loading_animation.dashed") }
        static var pulse: String { localized("loading_animation.pulse") }
        static func current(_ name: String) -> String {
            String(format: localized("loading_animation.current"), name)
        }
    }

    // MARK: - Time Format
    enum TimeFormat {
        static var system: String { localized("time_format.system") }
        static var twelveHour: String { localized("time_format.twelve_hour") }
        static var twentyFourHour: String { localized("time_format.twenty_four_hour") }
    }

    // MARK: - Appearance
    enum Appearance {
        static var system: String { localized("appearance.system") }
        static var light: String { localized("appearance.light") }
        static var dark: String { localized("appearance.dark") }
    }

    // MARK: - Settings General (Appearance)
    enum SettingsGeneralAppearance {
        static var section: String { localized("settings.general.appearance_section") }
        static var hint: String { localized("settings.general.appearance_hint") }
    }

    // MARK: - Web Login
    enum WebLogin {
        static var windowTitle: String { localized("weblogin.window_title") }
        static var codexWindowTitle: String { localized("weblogin.codex_window_title") }
        static var browserLogin: String { localized("weblogin.browser_login") }
        static var loading: String { localized("weblogin.loading") }
        static var codexWaitingForLogin: String { localized("weblogin.codex_waiting_for_login") }
        static var validating: String { localized("weblogin.validating") }
        static func success(_ name: String) -> String {
            String(format: localized("weblogin.success"), name)
        }
        static var cloudflareBlocked: String { localized("weblogin.cloudflare_blocked") }
        static var privacyNotice: String { localized("weblogin.privacy_notice") }

        // MARK: Claude OAuth 登录（系统浏览器）
        static var claudeOAuthPortBusy: String { localized("weblogin.claude_oauth_port_busy") }
        static var claudeOAuthManualHint: String { localized("weblogin.claude_oauth_manual_hint") }
        static var claudeOAuthManualPrompt: String { localized("weblogin.claude_oauth_manual_prompt") }
        static var claudeOAuthManualSubmit: String { localized("weblogin.claude_oauth_manual_submit") }
        static var claudeOAuthManualInvalid: String { localized("weblogin.claude_oauth_manual_invalid") }

        // MARK: Codex OAuth 登录（系统浏览器）
        static var codexOAuthPreparing: String { localized("weblogin.codex_oauth_preparing") }
        static var codexOAuthWaitingBrowser: String { localized("weblogin.codex_oauth_waiting_browser") }
        static var codexOAuthWaitingHint: String { localized("weblogin.codex_oauth_waiting_hint") }
        static var codexOAuthExchanging: String { localized("weblogin.codex_oauth_exchanging") }
        static var codexOAuthFailed: String { localized("weblogin.codex_oauth_failed") }
        static var codexOAuthTimeout: String { localized("weblogin.codex_oauth_timeout") }
        static var codexOAuthPortBusy: String { localized("weblogin.codex_oauth_port_busy") }
        static var codexOAuthReopenBrowser: String { localized("weblogin.codex_oauth_reopen_browser") }
        static var codexOAuthRetry: String { localized("weblogin.codex_oauth_retry") }
        // 回调粘贴提示沿用 Claude 回环回调的通用本地化文案
        static var codexOAuthManualHint: String { claudeOAuthManualHint }
        static var codexOAuthManualPrompt: String { claudeOAuthManualPrompt }
        static var codexOAuthManualSubmit: String { claudeOAuthManualSubmit }
        static var codexOAuthManualInvalid: String { claudeOAuthManualInvalid }
    }

    // MARK: - Settings General (Time Format)
    enum SettingsGeneralTimeFormat {
        static var section: String { localized("settings.general.time_format_section") }
        static var hint: String { localized("settings.general.time_format_hint") }
        static var preview: String { localized("settings.general.time_format_preview") }
    }

    // MARK: - Graph Type
    enum GraphType {
        static var ring: String { localized("graph_type.circular") }
        static var pace: String { localized("graph_type.linear") }
    }

    // MARK: - Graph Style Settings
    enum GraphStyle {
        static var title: String { localized("graph_style.title") }
        static var hint: String { localized("graph_style.hint") }
        static var circularDescription: String { localized("graph_style.circular_description") }
        static var linearDescription: String { localized("graph_style.linear_description") }
        static var weekdaysOnly: String { localized("graph_style.weekdays_only") }
        static var weekdaysOnlyDescription: String { localized("graph_style.weekdays_only_description") }
    }

    // MARK: - Helper Methods
    
    /// 本地化字符串辅助方法
    /// 根据用户设置的语言返回对应的本地化字符串
    /// - Parameter key: 本地化字符串的键名
    /// - Returns: 对应语言的本地化字符串
    private static func localized(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }
}
