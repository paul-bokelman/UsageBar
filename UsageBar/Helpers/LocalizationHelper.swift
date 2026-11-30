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
        static var cancel: String { localized("account.cancel") }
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
    
    

    
    
    
    // MARK: - Welcome View
    enum Welcome {

        // v2.0.0 Welcome Flow
    }
    
    // MARK: - Update
    enum Update {
        // 更新提示：菜单栏徽章 / 彩虹文字 / 弹窗横幅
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




    // MARK: - Web Login
    enum WebLogin {
        static var windowTitle: String { localized("weblogin.window_title") }
        static var codexWindowTitle: String { localized("weblogin.codex_window_title") }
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




    // MARK: - Helper Methods
    
    /// 本地化字符串辅助方法
    /// 根据用户设置的语言返回对应的本地化字符串
    /// - Parameter key: 本地化字符串的键名
    /// - Returns: 对应语言的本地化字符串
    private static func localized(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }
}
