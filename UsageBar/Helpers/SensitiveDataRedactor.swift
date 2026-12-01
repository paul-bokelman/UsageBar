//
//  SensitiveDataRedactor.swift
//  UsageBar
//
//  Created by Claude Code on 2025-12-01.
//  Copyright © 2025 f-is-h. All rights reserved.
//

import Foundation

/// 敏感数据脱敏工具
/// 提供统一的敏感信息脱敏方法，用于日志记录和诊断报告
/// 支持 Organization ID、Session Key 和文本中的敏感信息脱敏
nonisolated final class SensitiveDataRedactor {
    // Compiled once: redaction runs on every log line
    private static let sessionKeyRegex = try! NSRegularExpression(pattern: "sessionKey[=:]\\s*[\"']?([a-zA-Z0-9-]{20,})[\"']?", options: .caseInsensitive)
    private static let orgIdRegex = try! NSRegularExpression(pattern: "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", options: .caseInsensitive)
    private static let cookieRegex = try! NSRegularExpression(pattern: "Cookie:\\s*sessionKey=([a-zA-Z0-9-]{20,})", options: .caseInsensitive)
    private static let tokenFieldRegex = try! NSRegularExpression(pattern: "\"(access_?token|refresh_?token|id_?token|session_?token|token|authorization)\"\\s*:\\s*\"[^\"]+\"", options: .caseInsensitive)
    private static let jwtRegex = try! NSRegularExpression(pattern: "eyJ[A-Za-z0-9_-]{6,}\\.[A-Za-z0-9_-]{6,}\\.[A-Za-z0-9_-]+", options: [])

    // MARK: - Public Methods

    /// 脱敏文本中的敏感信息
    /// 使用正则表达式查找并替换文本中的 Organization ID 和 Session Key
    /// - Parameter text: 包含敏感信息的原始文本
    /// - Returns: 脱敏后的文本
    /// - Note: 用于日志和诊断输出，自动识别并脱敏常见格式
    static func redactText(_ text: String) -> String {
        var sanitized = text

        // 脱敏 Session Key (保留前4位和后4位)
        // 匹配模式: sessionKey=xxx 或 sessionKey: xxx
        do {
            let regex = Self.sessionKeyRegex
            let range = NSRange(sanitized.startIndex..., in: sanitized)
            sanitized = regex.stringByReplacingMatches(
                in: sanitized,
                options: [],
                range: range,
                withTemplate: "sessionKey=***REDACTED***"
            )
        }

        // 脱敏 Organization ID (UUID 格式)
        // 匹配模式: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        do {
            let regex = Self.orgIdRegex
            let range = NSRange(sanitized.startIndex..., in: sanitized)
            sanitized = regex.stringByReplacingMatches(
                in: sanitized,
                options: [],
                range: range,
                withTemplate: "********-****-****-****-************"
            )
        }

        // 脱敏 Cookie 中的 sessionKey
        // 匹配模式: Cookie: sessionKey=xxx
        do {
            let regex = Self.cookieRegex
            let range = NSRange(sanitized.startIndex..., in: sanitized)
            sanitized = regex.stringByReplacingMatches(
                in: sanitized,
                options: [],
                range: range,
                withTemplate: "Cookie: sessionKey=***REDACTED***"
            )
        }

        return sanitized
    }

    /// 脱敏文本中的令牌：JSON 令牌字段与裸 JWT
    ///
    /// `redactText` 只认 sessionKey / Organization ID 这类形态，认不出
    /// `"accessToken": "<JWT>"`。日志和诊断报告都要经过这一道。
    /// - Parameter text: 原始文本
    /// - Returns: 令牌被替换后的文本
    static func redactTokens(_ text: String) -> String {
        var sanitized = text

        // JSON 里的令牌字段：accessToken / access_token / refresh_token / id_token / token / authorization
        do {
            let regex = Self.tokenFieldRegex
            let range = NSRange(sanitized.startIndex..., in: sanitized)
            sanitized = regex.stringByReplacingMatches(
                in: sanitized,
                options: [],
                range: range,
                withTemplate: "\"$1\": \"***REDACTED***\""
            )
        }

        // 裸 JWT（三段 base64url）：兜住不在已知字段名下的令牌
        do {
            let regex = Self.jwtRegex
            let range = NSRange(sanitized.startIndex..., in: sanitized)
            sanitized = regex.stringByReplacingMatches(
                in: sanitized,
                options: [],
                range: range,
                withTemplate: "***REDACTED_JWT***"
            )
        }

        return sanitized
    }

    /// 脱敏一条日志消息
    ///
    /// `AppLog` 强制每条消息都过这里再写盘/写系统日志。我们靠自己的脱敏保证安全，
    /// 而不是靠 OSLog 的 `<private>` —— 后者只是默认不显示（装上 Apple 的 logging
    /// profile 即可读出），而且它会把错误详情一并埋掉，让日志失去诊断价值。
    /// - Parameter message: 原始日志消息
    /// - Returns: 可安全写入并公开展示的消息
    static func redactLogMessage(_ message: String) -> String {
        redactTokens(redactText(message))
    }

}
